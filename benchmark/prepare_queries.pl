#!/usr/bin/env perl
# =============================================================================
# benchmark/prepare_queries.pl - Pre-Process Random Benchmark Query Generator
#
# Scans the source TSV dataset BEFORE any engine benchmark starts and generates
# a shared random query set (JSON) so that all engines execute the exact same
# randomized queries without in-process query generation overhead or bias.
#
# Usage:
#   perl benchmark/prepare_queries.pl total=5000
#   perl benchmark/prepare_queries.pl total=5000 seed=12345 output=benchmark/results/queries_5000.json
# =============================================================================

use 5.016;
use strict;
use warnings;
use utf8;
use open ':std', ':utf8';
use FindBin qw($Bin);
use lib "$Bin/lib";
use File::Spec;
use File::Path qw(make_path);
use JSON::PP;
use DataNormalizer;

my %args;
foreach my $arg (@ARGV) {
    if ($arg =~ /^-{0,2}([\w\-]+)=(.*)$/) {
        my $k = lc $1; $k =~ s/-/_/g;
        $args{ $k } = $2;
    }
    elsif ($arg =~ /^-{1,2}([\w\-]+)$/) {
        my $k = lc $1; $k =~ s/-/_/g;
        $args{ $k } = 1;
    }
}

my $total = int($args{total} || $args{limit} || 1000);
my $seed  = int($args{seed} || (time() ^ $$ ^ int(rand(1000000))));
srand($seed);

my $master_tsv = $args{master} || File::Spec->catfile($Bin, 'data', 'imdb_movies_master.tsv');
if (! -f $master_tsv) {
    my $alt = File::Spec->catfile($Bin, 'data', 'imdb_movies.tsv');
    $master_tsv = $alt if -f $alt;
}
die "[ERROR] Master data file not found: $master_tsv\n" unless -f $master_tsv;

my $results_dir = File::Spec->catfile($Bin, 'results');
make_path($results_dir) unless -d $results_dir;
my $output_file = $args{output} || File::Spec->catfile($results_dir, "queries_${total}.json");

print "[PREPARE] Scanning $total records from $master_tsv (seed=$seed) ...\n";
my $norm_data = DataNormalizer->normalize_file($master_tsv, $total);
my $loaded_count = scalar @{ $norm_data->{movies} };
die "[ERROR] Not enough records in master file (requested: $total, found: $loaded_count)\n" if $loaded_count < $total;

# 1. Random Point Read IDs
my $read_queries = $total >= 1000 ? 1000 : $total;
my @point_read_ids = map { int(rand($total)) + 1 } (1 .. $read_queries);

# 2. Random Paginated Scan Offset (70% - 80%)
my $offset_ratio = 0.70 + rand(0.10);
my $offset_start = int($total * $offset_ratio);
my $offset_limit = 20;

# 3. Random Director, Genre, Year Range & Multi-Word Query
my %dir_counts;
my %dir_id_to_name = map { $_->[0] => $_->[1] } @{ $norm_data->{directors} };
for my $m (@{ $norm_data->{movies} }) {
    my $n = $dir_id_to_name{ $m->[3] } // '';
    $dir_counts{ $m->[3] }++ if $m->[3] && $n !~ /unknown/i;
}
my @eligible_dirs = sort grep { $dir_counts{$_} && $dir_counts{$_} >= 5 } keys %dir_counts;
@eligible_dirs = sort keys %dir_counts unless @eligible_dirs;

my $target_dir_id   = $eligible_dirs[ int(rand(@eligible_dirs)) ];
my $target_director = $dir_id_to_name{$target_dir_id} // 'Director';

my @dir_movies = grep { $_->[3] == $target_dir_id } @{ $norm_data->{movies} };
my $sample_m   = $dir_movies[ int(rand(@dir_movies)) ] // $norm_data->{movies}->[0];

my %gen_id_to_name  = map { $_->[0] => $_->[1] } @{ $norm_data->{genres} };
my $g_id              = (split /,/, $sample_m->[7] // '')[0] // 1;
my $filter_genre_name = $gen_id_to_name{$g_id} // 'Drama';
my $filter_genre_id   = $norm_data->{gen_map}{$filter_genre_name} // $g_id;
my $filter_lang_id    = $norm_data->{lang_map}{'English'} // 1;
my $filter_year_min   = $sample_m->[5] ? ($sample_m->[5] - 5) : 1980;
my $filter_year_max   = $filter_year_min + 26;

my @words = grep {
    length($_) >= 3 && $_ !~ /^(the|and|for|with|from|der|die|das|und|les|des|une)$/i
} split(/\s+/, $sample_m->[2] // '');
my $mw_title_word = $words[0] // 'Movie';

my @dir_words   = grep { length($_) >= 3 } split(/\s+/, $target_director);
my $mw_dir_word = $dir_words[-1] // $target_director;
my $mw_query    = "$mw_title_word $mw_dir_word";

# 4. Random Omnibox Queries (3 queries)
my @omnibox_queries;
for (1 .. 3) {
    for (1 .. 100) {
        my $cand     = $norm_data->{movies}->[ int(rand(@{ $norm_data->{movies} })) ];
        my $cand_dir = $dir_id_to_name{ $cand->[3] } // '';
        my @c_words  = grep {
            length($_) >= 3 && $_ !~ /^(the|and|for|with|from|der|die|das|und|les|des|une)$/i
        } split(/\s+/, $cand->[2] // '');
        if ($cand_dir && $cand_dir !~ /unknown/i && @c_words && $cand->[5] && $cand->[5] > 1920) {
            my @d_parts = grep { length($_) >= 3 } split(/\s+/, $cand_dir);
            my $d_last  = $d_parts[-1] // $cand_dir;
            push @omnibox_queries, lc("$d_last " . $cand->[5] . " " . $c_words[0]);
            last;
        }
    }
}
if (!@omnibox_queries) {
    push @omnibox_queries, lc("$mw_dir_word " . ($sample_m->[5] // 1910) . " $mw_title_word");
}

my $payload = {
    total              => $total,
    seed               => $seed,
    master_tsv         => $master_tsv,
    point_read_ids     => \@point_read_ids,
    offset_start       => $offset_start,
    offset_limit       => $offset_limit,
    target_dir_id      => $target_dir_id,
    target_director    => $target_director,
    filter_dir_id      => $target_dir_id,
    filter_dir_name    => $target_director,
    filter_genre_id    => $filter_genre_id,
    filter_genre_name  => $filter_genre_name,
    filter_language_id => $filter_lang_id,
    filter_year_min    => $filter_year_min,
    filter_year_max    => $filter_year_max,
    mw_title_word      => $mw_title_word,
    mw_dir_word        => $mw_dir_word,
    mw_query           => $mw_query,
    omnibox_queries    => \@omnibox_queries,
};

my $json_text = JSON::PP->new->utf8->pretty->encode($payload);
open my $ofh, '>:encoding(UTF-8)', $output_file or die "Cannot write $output_file: $!";
print $ofh $json_text;
close $ofh;

print "[PREPARE] Shared query set written to: $output_file\n";
print "          -> Point Reads : " . scalar(@point_read_ids) . " random IDs\n";
print "          -> Scan Offset : $offset_start (limit $offset_limit)\n";
print "          -> Director    : $target_director (id=$target_dir_id), Genre: $filter_genre_name\n";
print "          -> Multi-Word  : '$mw_query'\n";
print "          -> Omnibox     : " . join(' | ', @omnibox_queries) . "\n";

exit 0;
