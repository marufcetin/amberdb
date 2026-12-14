#!/usr/bin/perl

# benchmark/run_benchmark.pl - Multi-Engine Isolated Benchmark Orchestrator
#
# Runs isolated benchmark tests for each requested engine in separate OS processes
# with cooldown intervals, optional A/B + B/A counterbalancing, then aggregates
# the final report.
#
# USAGE:
#   perl benchmark/run_benchmark.pl total=1000
#   perl benchmark/run_benchmark.pl total=5000 motors=amberdb,sqlite
#   perl benchmark/run_benchmark.pl total=600000 motors=amberdb,sqlite action=read -counterbalance cooldown=10

use 5.016;
use strict;
use warnings;
use FindBin qw($Bin);
use File::Spec;
use JSON::PP;
use Time::HiRes qw(sleep);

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

my $total          = int($args{total} || 1000);
my $motors_str     = $args{motors} || $args{engines} || 'amberdb,sqlite';
my @motors         = grep { $_ ne '' } map { s/^\s+|\s+$//gr } split /,/, $motors_str;
my $with_index     = 1;
my $index_flag     = $with_index ? "-with-index" : "";
my $action         = lc($args{action} || '');
my $action_flag    = $action ? "action=$action" : "";
my $warmup_flag    = $args{warmup} ? "-warmup" : "";
my $cooldown       = defined $args{cooldown} ? int($args{cooldown}) : 10;
my $counterbalance = ($args{counterbalance} && @motors > 1) ? 1 : 0;
my $seed           = int($args{seed} || (time() ^ $$ ^ int(rand(1000000))));

my $perl           = $^X;
my $prepare_script = File::Spec->catfile( $Bin, 'prepare_queries.pl' );
my $test_script    = File::Spec->catfile( $Bin, 'test.pl' );
my $report_script  = File::Spec->catfile( $Bin, 'report.pl' );
my $results_dir    = File::Spec->catfile( $Bin, 'results' );
my $queries_file   = $args{queries} || File::Spec->catfile( $results_dir, "queries_${total}.json" );

my $mode_str = $with_index ? "INDEXED" : "UNINDEXED";
print "\n";
print "======================================================================\n";
print " AMBERDB MULTI-ENGINE BENCHMARK ORCHESTRATOR\n";
print " Dataset Size  : $total records\n";
print " Index Mode    : $mode_str\n";
print " Engines       : " . join(', ', @motors) . "\n";
print " Cooldown      : ${cooldown}s between runs\n";
print " Counterbalance: " . ($counterbalance ? "ON (A->B then B->A, averaged)" : "OFF (single pass)") . "\n";
print " Process Mode  : Strictly Isolated (Fresh Process per Engine)\n";
print "======================================================================\n\n";

if (!$args{queries}) {
    print ">>> [PRE-PROCESS] Generating shared random query set for all engines <<<\n";
    my $prep_cmd = qq{"$perl" "$prepare_script" total=$total seed=$seed output="$queries_file"};
    my $prep_rc  = system($prep_cmd);
    die "[ERROR] Failed to prepare shared queries (exit code: $prep_rc)\n" if $prep_rc != 0;
}

my @rounds = $counterbalance ? ( \@motors, [ reverse @motors ] ) : ( \@motors );
my %round_results;
my $json = JSON::PP->new->utf8->pretty;

for my $r_idx (0 .. $#rounds) {
    my $round_num = $r_idx + 1;
    my @order     = @{ $rounds[$r_idx] };
    print "\n--- ROUND $round_num/" . scalar(@rounds) . " (Order: " . join(' -> ', @order) . ") ---\n"
        if $counterbalance;

    foreach my $motor (@order) {
        print "\n>>> Launching isolated process for engine: $motor (total: $total, mode: $mode_str) <<<\n";
        my $cmd = qq{"$perl" -Ilib "$test_script" motor=$motor total=$total $index_flag $action_flag $warmup_flag queries="$queries_file"};
        my $rc  = system($cmd);
        warn "[WARNING] Engine $motor exited with code: $rc\n" if $rc != 0;

        if ($counterbalance) {
            my $res_file = File::Spec->catfile( $results_dir, "${motor}_${total}_indexed.json" );
            if (open my $fh, '<:encoding(UTF-8)', $res_file) {
                my $c = do { local $/; <$fh> };
                close $fh;
                push @{ $round_results{$motor} }, eval { $json->decode($c) };
            }
        }

        if ($cooldown > 0) {
            print "\n[COOL DOWN] Pausing ${cooldown} seconds for CPU/RAM and Page Cache to settle...\n";
            sleep($cooldown);
        }
    }
}

if ($counterbalance) {
    print "\n>>> [AGGREGATE] Averaging Round 1 (A->B) and Round 2 (B->A) metrics <<<\n";
    foreach my $motor (@motors) {
        my $runs = $round_results{$motor} || [];
        next unless @$runs == 2 && $runs->[0] && $runs->[1];
        my ($r1, $r2) = @$runs;

        my $avg_num = sub {
            my ($a, $b, $fmt) = @_;
            return $a unless defined $a && defined $b;
            my $v = ($a + $b) / 2;
            return defined $fmt ? sprintf($fmt, $v) : $v;
        };

        if ($action ne 'read') {
            $r1->{ingest}{elapsed_sec}     = $avg_num->($r1->{ingest}{elapsed_sec},     $r2->{ingest}{elapsed_sec},     "%.4f");
            $r1->{ingest}{records_per_sec} = $avg_num->($r1->{ingest}{records_per_sec}, $r2->{ingest}{records_per_sec}, "%.0f");
            $r1->{ingest}{ram_peak_mb}     = $avg_num->($r1->{ingest}{ram_peak_mb},     $r2->{ingest}{ram_peak_mb},     "%.2f");
            $r1->{ingest}{ram_diff_mb}     = $avg_num->($r1->{ingest}{ram_diff_mb},     $r2->{ingest}{ram_diff_mb},     "%.2f");
            $r1->{ingest}{cpu_total_sec}   = $avg_num->($r1->{ingest}{cpu_total_sec},   $r2->{ingest}{cpu_total_sec},   "%.4f");
        }

        for my $k (qw(qps avg_us min_us p95_us max_us)) {
            my $fmt = $k eq 'qps' ? "%.0f" : "%.1f";
            $r1->{point_read}{$k} = $avg_num->($r1->{point_read}{$k}, $r2->{point_read}{$k}, $fmt);
        }
        $r1->{paginated_read_all}{duration_ms}     = $avg_num->($r1->{paginated_read_all}{duration_ms},     $r2->{paginated_read_all}{duration_ms},     "%.2f");
        $r1->{single_block_fetch}{duration_ms}     = $avg_num->($r1->{single_block_fetch}{duration_ms},     $r2->{single_block_fetch}{duration_ms},     "%.2f");
        $r1->{complex_query}{duration_ms}          = $avg_num->($r1->{complex_query}{duration_ms},          $r2->{complex_query}{duration_ms},          "%.2f");
        $r1->{director_year_query}{duration_ms}    = $avg_num->($r1->{director_year_query}{duration_ms},    $r2->{director_year_query}{duration_ms},    "%.2f");
        $r1->{multiword_blocks_query}{duration_ms} = $avg_num->($r1->{multiword_blocks_query}{duration_ms}, $r2->{multiword_blocks_query}{duration_ms}, "%.2f");

        foreach my $q (keys %{ $r1->{omnibox_search} || {} }) {
            next unless $r2->{omnibox_search}{$q};
            $r1->{omnibox_search}{$q}{duration_ms} = $avg_num->(
                $r1->{omnibox_search}{$q}{duration_ms},
                $r2->{omnibox_search}{$q}{duration_ms},
                "%.2f"
            );
        }

        my $encoded = $json->encode($r1);
        for my $fname ("${motor}_${total}_indexed.json", "${motor}_${total}.json") {
            my $p = File::Spec->catfile($results_dir, $fname);
            open my $fh, '>:encoding(UTF-8)', $p or die "Cannot write $p: $!";
            print $fh $encoded;
            close $fh;
        }
    }
}

print "\n======================================================================\n";
print " GENERATING CONSOLIDATED BENCHMARK REPORT\n";
print "======================================================================\n";
my $rep_cmd = qq{"$perl" -Ilib "$report_script" total=$total $index_flag};
system($rep_cmd);

exit 0;
