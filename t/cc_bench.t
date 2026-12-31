#! /usr/bin/env perl
# B::CC with the numeric benchmarks nbody and spectral-norm, with -O1 and
# with -O2, which infers their num lexicals with -ftype-infer.
# For the timings see README.
use strict;
BEGIN {
  if ($ENV{PERL_CORE}) {
    @INC = ('t', '../../lib');
  } else {
    unshift @INC, 't';
  }
  require TestBC;
}
use Test::More tests => 5;

sub slurp {
  my $file = shift;
  open my $fh, '<', $file or die "$file: $!";
  local $/;
  <$fh>;
}
my $nbody = slurp("t/nbody.pl");
my $spectralnorm = slurp("t/spectralnorm.pl");

for my $O (qw(-O1 -O2)) {
  ctest( $O eq '-O1' ? 1 : 3, '^-0\.169075164\n-0\.169087605$', "CC,$O",
         "ccode_nbody", $nbody, "nbody 1000 with CC $O" );
  ctest( $O eq '-O1' ? 2 : 4, '^1\.274219991$', "CC,$O",
         "ccode_spectralnorm", $spectralnorm, "spectral-norm 100 with CC $O" );
}

# The speed of nbody with -O2: its seven arrays are C arrays of doubles and
# its three subs C functions. With one of them missing the result is the
# same, but 30x slower.
my $X = $^X =~ m/\s/ ? qq{"$^X"} : $^X;
my $Mblib = Mblib;
my $cfile = "ccode_nbody_y.c";
my ($result, $out, $stderr) =
  run_cmd("$X $Mblib -MO=-qq,CC,-O2,-Dy,-o$cfile t/nbody.pl", 300);
my $c = -e $cfile ? slurp($cfile) : '';
my @inferred = sort $c =~ m{/\* (native array \@\w+|direct sub \w+): (?:\{[\w,]+\} => NV\[5\]|direct\d+_\w+\(\)) \*/}g;
is( "@inferred",
    join( " ", ( map { "direct sub $_" } qw(advance energy offset_momentum) ),
          ( map { "native array \@$_" } qw(mass vxs vys vzs xs ys zs) ) ),
    "nbody with CC -O2: native arrays and direct subs" )
  or diag($stderr);
unlink $cfile;
