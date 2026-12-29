package AmberDB::Base::Validator;

use 5.016;
use warnings;
use parent 'AmberDB::Base';

our $VERSION = '5.26.8';
my  $CREATED = '2026-12-28';

# =====================================================================
# SCHEMA-LEVEL STORAGE VALIDATION & TYPE CONVERSION
# Universal storage types only (no app-level rules such as email/gsm).
# Supported valid flags (comma-separated string or arrayref):
#   none      - bypass validation/coercion for this block
#   correct   - normalize/coerce invalid values (default)
#   reject    - fail validation on invalid type or empty not_null value
#   not_null  - fail validation on undef or empty value (after auto_date)
#   auto_date - populate YYYY-MM-DD when a date block is empty
#   unique    - enforced via AmberDB::Base::Index (.unq)
# =====================================================================

my sub _parse_flags {
    my ($raw) = @_;
    return () unless defined $raw;
    my @parts = ( ref($raw) eq 'ARRAY' ) ? @$raw : split( /[,;\s]+/, "$raw" );
    my %flags;
    for my $p (@parts) {
        next unless defined $p && length $p;
        $flags{ lc($p) } = 1;
    }
    return %flags;
}

my sub _is_empty {
    my ($val) = @_;
    return 1 if !defined $val;
    if ( !ref($val) ) {
        return 1 if $val eq '' || $val =~ /\A\s+\z/;
    }
    elsif ( ref($val) eq 'ARRAY' ) {
        return 1 if !@$val;
    }
    elsif ( ref($val) eq 'HASH' ) {
        return 1 if !keys %$val;
    }
    return 0;
}

# Normalizes and validates a single field value according to schema block definition.
# Usage:
#   my $clean_val = $adb->enc_field($blk_def, $val);
#   my ( $ok, $clean_val, $err ) = $adb->enc_field($blk_def, $val);
# ------------------------------------------------
sub enc_field {
    my ( $self, $blk, $val ) = @_;
    return wantarray ? ( 1, $val, undef ) : $val unless $blk && ref($blk) eq 'HASH';

    my %flags = _parse_flags( $blk->{valid} );
    return wantarray ? ( 1, $val, undef ) : $val if $flags{none};

    my $type   = lc( $blk->{type} // 'text' );
    my $reject = $flags{reject} ? 1 : 0;
    my $label  = $blk->{id} // $blk->{name} // 'field';
    my $err;

    # auto_date runs before not_null check so empty date blocks can be auto-filled
    if ( ( $type eq 'date' || $type eq 'datetime' || $type eq 'date_short' || $type eq 'date_long' )
        && ( !defined $val || $val eq '' )
        && $flags{auto_date} )
    {
        $val = $self->year . '-' . $self->month . '-' . $self->day;
    }

    if ( $flags{not_null} && _is_empty($val) ) {
        $err = "[DB_VALID] Block '$label' cannot be empty";
    }
    # 1. Type: number / num (integer, float, negative support)
    elsif ( $type eq 'num' || $type eq 'number' || $type eq 'numeric' || $type eq 'int' || $type eq 'float' || $type eq 'decimal' ) {
        if ( defined $val && length("$val") ) {
            ( my $trimmed = "$val" ) =~ s/^\s+|\s+$//g;
            if ( $trimmed =~ /\A[+-]?[0-9]+(?:\.[0-9]+)?\z/ ) {
                $val = 0 + $trimmed;
            }
            elsif ($reject) {
                $err = "[DB_VALID] Block '$label' must be numeric";
            }
            else {
                $val = 0;
            }
        }
        else {
            $val = 0;
        }
    }
    # 2. Type: ascii
    elsif ( $type eq 'ascii' ) {
        if ( defined $val && length("$val") ) {
            if ( $reject && "$val" =~ /[^\x00-\x7f]/ ) {
                $err = "[DB_VALID] Block '$label' must contain only ASCII characters";
            }
            else {
                $val = $self->to_ascii("$val") unless $reject;
            }
        }
        else {
            $val = '';
        }
    }
    # 3. Type: date
    elsif ( $type eq 'date' || $type eq 'datetime' || $type eq 'date_short' || $type eq 'date_long' ) {
        if ( defined $val && length("$val") ) {
            if ($reject) {
                ( my $trimmed = "$val" ) =~ s/^\s+|\s+$//g;
                my $ok = ( $trimmed =~ /\A\d{4}-\d{2}-\d{2}(?:[ T]\d{2}:\d{2}(?::\d{2})?)?\z/
                        || $trimmed =~ /\A\d{8,14}\z/ );
                if ($ok) {
                    $val = $trimmed;
                }
                else {
                    $err = "[DB_VALID] Block '$label' must be a valid date";
                }
            }
        }
        else {
            $val //= '';
        }
    }
    # 4. Type: array / repeat / loop
    elsif ( $type eq 'array' || $type eq 'list' || $type eq 'repeat' || $type eq 'repeats' || $type eq 'loop' ) {
        if ( defined $val ) {
            if ( ref($val) eq 'ARRAY' ) {
                # ok
            }
            elsif ( ref($val) ) {
                if ($reject) {
                    $err = "[DB_VALID] Block '$label' must be an ARRAY reference";
                }
                else {
                    $val = [$val];
                }
            }
            elsif ( length("$val") ) {
                $val = [ split /[,|]/, "$val" ];
            }
            else {
                $val = [];
            }
        }
        else {
            $val = [];
        }
    }
    # 5. Type: hash
    elsif ( $type eq 'hash' || $type eq 'dict' || $type eq 'json' ) {
        if ( defined $val && ref($val) eq 'HASH' ) {
            # ok
        }
        elsif ( $reject && defined $val && length("$val") ) {
            $err = "[DB_VALID] Block '$label' must be a HASH reference";
        }
        else {
            $val = {};
        }
    }
    # 6. Type: text / string / option
    elsif ( $type eq 'text' || $type eq 'string' || $type eq 'tinytext' || $type eq 'html' || $type eq 'option' ) {
        $val //= '';
    }
    # 7. Type: binary / base64
    elsif ( $type eq 'binary' || $type eq 'base64' ) {
        $val //= '';
    }
    # 8. Type: auto_id
    elsif ( $type eq 'auto_id' || $type eq 'autoid' ) {
        # auto_id is handled by table_autoid
    }

    if ( defined $err ) {
        return ( 0, undef, $err ) if wantarray;
        $self->transact_error( $label, $err );
        return undef;
    }

    return wantarray ? ( 1, $val, undef ) : $val;
}

# Normalizes and validates field values according to schema block definitions prior to encoding/writing.
# Usage:
#   my @clean_fields = $adb->enc_validate($tableid, \@fields, $has_id);
# ------------------------------------------------
sub enc_validate {
    my ( $self, $tableid, $fields_ref, $has_id ) = @_;

    return wantarray ? () : [] unless defined $fields_ref;
    my @fields = ( ref($fields_ref) eq 'ARRAY' ) ? @$fields_ref : ($fields_ref);
    return wantarray ? @fields : \@fields unless @fields;

    # Bypass in simple mode or when no tableid is given
    return wantarray ? @fields : \@fields
        if $self->config('use_simple') || !defined $tableid || $tableid eq '';

    my $table_info = $self->table_info($tableid);
    return wantarray ? @fields : \@fields
        unless $table_info && ref( $table_info->{blocks} ) eq 'ARRAY' && @{ $table_info->{blocks} };

    my $blocks = $table_info->{blocks};
    my @cleaned;

    for ( my $i = 0 ; $i < @fields ; $i++ ) {
        my $blk_idx = $has_id ? $i : ( $i + 1 );
        my $blk     = $blocks->[$blk_idx];
        if ( !$blk && $table_info->{repeat_start} && $blk_idx >= $table_info->{repeat_start} ) {
            $blk = $blocks->[ $table_info->{repeat_start} ] // $blocks->[-1];
        }
        my ( $ok, $val, $err ) = $self->enc_field( $blk, $fields[$i] );
        if ( !$ok ) {
            $self->transact_error( $tableid, $err );
            return;
        }
        push @cleaned, $val;
    }

    return wantarray ? @cleaned : \@cleaned;
}

# Normalizes and casts a single field value according to schema block definition upon decoding/reading.
# Usage:
#   my $decoded_val = $adb->dec_field($blk_def, $val);
# ------------------------------------------------
sub dec_field {
    my ( $self, $blk, $val ) = @_;
    return $val unless $blk && ref($blk) eq 'HASH';

    my $type = lc( $blk->{type} // 'text' );

    # 1. Type: number / num -> Ensure numeric scalar (0 + $val)
    if ( $type eq 'num' || $type eq 'number' || $type eq 'numeric' || $type eq 'int' || $type eq 'float' || $type eq 'decimal' ) {
        if ( defined $val && length("$val") ) {
            ( my $trimmed = "$val" ) =~ s/^\s+|\s+$//g;
            if ( $trimmed =~ /\A[+-]?[0-9]+(?:\.[0-9]+)?\z/ ) {
                $val = 0 + $trimmed;
            }
            else {
                $val = 0;
            }
        }
        else {
            $val = 0;
        }
    }
    # 2. Type: array / repeat / loop -> Ensure ARRAY ref
    elsif ( $type eq 'array' || $type eq 'list' || $type eq 'repeat' || $type eq 'repeats' || $type eq 'loop' ) {
        if ( !defined $val ) {
            $val = [];
        }
        elsif ( ref($val) ne 'ARRAY' ) {
            $val = length("$val") ? [ split /[,|]/, "$val" ] : [];
        }
    }
    # 3. Type: hash -> Ensure HASH ref
    elsif ( $type eq 'hash' || $type eq 'dict' || $type eq 'json' ) {
        if ( !defined $val || ref($val) ne 'HASH' ) {
            $val = {};
        }
    }
    # 4. Text / ASCII / Date / Binary / Option
    else {
        $val //= '';
    }

    return $val;
}

# Normalizes and casts field values according to schema block definitions upon decoding/reading.
# Usage:
#   my @decoded_fields = $adb->dec_validate($tableid, \@fields, $has_id);
# ------------------------------------------------
sub dec_validate {
    my ( $self, $tableid, $fields_ref, $has_id ) = @_;

    return wantarray ? () : [] unless defined $fields_ref;
    my @fields = ( ref($fields_ref) eq 'ARRAY' ) ? @$fields_ref : ($fields_ref);
    return wantarray ? @fields : \@fields unless @fields;

    # Bypass in simple mode or when no tableid is given
    return wantarray ? @fields : \@fields
        if $self->config('use_simple') || !defined $tableid || $tableid eq '';

    my $table_info = $self->table_info($tableid);
    return wantarray ? @fields : \@fields
        unless $table_info && ref( $table_info->{blocks} ) eq 'ARRAY' && @{ $table_info->{blocks} };

    my $blocks = $table_info->{blocks};
    my @cleaned;

    for ( my $i = 0 ; $i < @fields ; $i++ ) {
        my $blk_idx = $has_id ? $i : ( $i + 1 );
        my $blk     = $blocks->[$blk_idx];
        if ( !$blk && $table_info->{repeat_start} && $blk_idx >= $table_info->{repeat_start} ) {
            $blk = $blocks->[ $table_info->{repeat_start} ] // $blocks->[-1];
        }
        push @cleaned, $self->dec_field( $blk, $fields[$i] );
    }

    return wantarray ? @cleaned : \@cleaned;
}

1;

__END__

=head1 NAME

AmberDB::Base::Validator - Schema-level storage validation and type conversion for AmberDB

=head1 DESCRIPTION

Centralizes write-time (C<enc_field>, C<enc_validate>) and read-time
(C<dec_field>, C<dec_validate>) validation and coercion for universal storage
types (C<auto_id>, C<num>, C<ascii>, C<date>, C<array>, C<hash>, C<text>,
C<option>, C<binary>) and block C<valid> flags (C<none>, C<correct>, C<reject>,
C<not_null>, C<auto_date>, C<unique>). Application-level formats such as email
or phone/GSM belong in the application layer (e.g. C<Misk::Util::String> /
C<Misk::Util::Validator>).

=head1 AUTHOR

Maruf Çetin E<lt>marufcetin@gmail.comE<gt>

=head1 LICENSE AND COPYRIGHT

Copyright (C) 2026 Maruf Çetin.

This library is free software; you can redistribute it and/or modify it
under the terms of the Artistic License 2.0.

=cut
