#! /usr/bin/env perl
# One-line programs of ordinary usage, mostly with state made at
# compile-time: t/programs.txt, one program per line. Each is run by perl,
# and must print the same with B::C -O0 and with B::Bytecode. Also with
# B::C -O3 with BC_PROGRAMS_O3=1 or .git, which doubles the run time.
# BC_PROGRAMS=3,10-12 runs some lines only.
use strict;
use Test::More;
use Config;

my $file = 't/programs.txt';
open my $fh, '<', $file or plan skip_all => "no $file";
my @programs = grep { /\S/ } <$fh>;
close $fh;
chomp @programs;

# The lines which are known to fail, by backend
my %todo = (
  c  => { map { $_ => 1 } 14, 16, 21 },
  bc => { map { $_ => 1 } 14, 16, 21, 25, 26, 58, 59, 61 },
);
my %only;
if ( my $only = $ENV{BC_PROGRAMS} ) {
  for ( split /,/, $only ) {
    my ( $from, $to ) = /^(\d+)(?:-(\d+))?$/ or next;
    $only{$_} = 1 for $from .. ( $to || $from );
  }
}
my $have_bc = -e "blib/arch/auto/ByteLoader/ByteLoader.$Config{dlext}";
my @backends = ( 'c -O0', ( $ENV{BC_PROGRAMS_O3} || -d '.git' ? 'c -O3' : () ), ( $have_bc ? 'bc' : () ) );
plan tests => @programs * @backends;

my @perl = ( $^X, '-Iblib/arch', '-Iblib/lib' );
my $exe  = $^O eq 'MSWin32' ? '.exe' : '';
my $null = $^O eq 'MSWin32' ? '' : ' </dev/null';

sub run {
  my $out = `@_ 2>&1$null`;
  return ( $out, $? );
}

for my $i ( 1 .. @programs ) {
  my $base = "programs_$i";
  my ( $pl, $c, $bin, $plc ) = ( "$base.pl", "$base.c", "$base$exe", "$base.plc" );
  for my $backend (@backends) {
  SKIP: {
      skip "line $i not selected", 1 if %only and !$only{$i};
      open my $out, '>', $pl or die "$pl: $!";
      print $out $programs[ $i - 1 ], "\n";
      close $out;
      my ( $expected, $status ) = run( $^X, $pl );
      skip "line $i: perl $] fails it", 1 if $status;
      my ( $got, $ok, $why ) = ( '', 0, 'compile' );
      if ( $backend eq 'bc' ) {
        ( $got, $status ) = run( @perl, "-MO=-qq,Bytecode,-o$plc", $pl );
        ( $got, $status ) = run( @perl, '-MByteLoader', $plc ) if !$status and -s $plc;
      }
      else {
        my ($opt) = $backend =~ /(-O\d)/;
        ( $got, $status ) = run( @perl, "-MO=-qq,C,$opt,-o$c", $pl );
        ( $got, $status ) = run( @perl, 'script/cc_harness', '-q', '-o', $bin, $c )
          if !$status and -s $c;
        ( $got, $status ) = run("./$bin") if !$status and -e $bin;
      }
      $ok = !$status && $got eq $expected;
      my ($tag) = $backend =~ /^(\w+)/;
      local $TODO = "line $i with $backend" if $todo{$tag}{$i};
      is( $ok ? $expected : "status $status: $got", $expected, "$backend line $i" );
    }
  }
  unlink $pl, $c, $bin, $plc;
}
