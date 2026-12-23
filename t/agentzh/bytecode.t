#! /usr/bin/env perl
# The corpus of agentzh's fork with B::Bytecode and ByteLoader, see Corpus.pm.
# BC_BLOCKS=60,100-110 runs some blocks only.
use strict;
use Test::More;
use Config;
use lib 't/agentzh';
use Corpus;

plan skip_all => "no ByteLoader"
  unless -e "blib/arch/auto/ByteLoader/ByteLoader.$Config{dlext}";
my @blocks = Corpus::blocks();
plan tests => scalar @blocks;
my $todo = Corpus::todo('bc');
my @perl = Corpus::perl();

for my $n (@blocks) {
SKIP: {
    skip "block $n: not with perl $]", 1 unless Corpus::runnable($n);
    my $plc = "agentzh_bc_$n.plc";
    unlink $plc;
    my ( $out, $status ) =
      Corpus::run( 120, @perl, "-MO=-qq,Bytecode,-o$plc", Corpus::source($n) );
    my $ok = !$status && -s $plc;
    my $why = $ok ? '' : 'compile';
    if ($ok) {
      ( $out, $status ) = Corpus::run( 60, @perl, '-MByteLoader', $plc );
      $ok  = !$status && Corpus::matches( $out, $n );
      $why = $status ? "status $status" : 'output';
    }
    local $TODO = "block $n" if $todo->{$n};
    ok( $ok, "bytecode block $n" ) or do {
      $out = substr( $out, 0, 300 ) if defined $out;
      diag("$why: $out") unless $TODO;
    };
    unlink $plc;
  }
}
