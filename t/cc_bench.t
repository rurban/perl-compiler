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
use Test::More tests => 4;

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
