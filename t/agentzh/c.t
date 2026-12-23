#! /usr/bin/env perl
# The corpus of agentzh's fork with B::C, see Corpus.pm.
# One test per block: it must pass compiled with -O0 and with -O3. A block
# with the tag c (c-cperl with cperl) in t/agentzh/TODO fails with one of them.
# An author test, the full corpus takes long: only with .git or BC_CORPUS=1.
# BC_BLOCKS=60,100-110 runs some blocks only.
use strict;
use Test::More;
use Config;
use lib 't/agentzh';
use Corpus;

plan skip_all => "author test, set BC_CORPUS=1"
  unless -d '.git' or $ENV{BC_CORPUS};
my @blocks = Corpus::blocks();
plan tests => scalar @blocks;
my $todo = Corpus::todo('c');
my @perl = Corpus::perl();
my $exe  = $^O eq 'MSWin32' ? '.exe' : '';

for my $n (@blocks) {
SKIP: {
    skip "block $n: not with perl $]", 1 unless Corpus::runnable($n);
    my ( $ok, $why, $out ) = ( 1, '', '' );
    for my $opt (qw(-O0 -O3)) {
      my $base = "agentzh_c_$n";
      my ( $c, $bin ) = ( "$base.c", "$base$exe" );
      unlink $c, $bin;
      ( $out, my $status ) =
        Corpus::run( 300, @perl, "-MO=-qq,C,$opt,-o$c", Corpus::source($n) );
      if ( $status or !-s $c ) {
        ( $ok, $why ) = ( 0, "$opt compile" );
      }
      else {
        ( $out, $status ) = Corpus::run( 300, @perl,
          File::Spec->catfile( 'script', 'cc_harness' ), '-q', '-o', $bin, $c );
        if ( $status or !-e $bin ) {
          ( $ok, $why ) = ( 0, "$opt cc" );
        }
        else {
          ( $out, $status ) =
            Corpus::run( 60, File::Spec->catfile( File::Spec->curdir, $bin ) );
          $ok  = !$status && Corpus::matches( $out, $n );
          $why = $status ? "$opt status $status" : "$opt output";
        }
      }
      unlink $c, $bin;
      last unless $ok;
    }
    local $TODO = "block $n" if $todo->{$n};
    ok( $ok, "c block $n" ) or do {
      $out = substr( $out, 0, 300 ) if defined $out;
      diag("$why: $out") unless $TODO;
    };
  }
}
