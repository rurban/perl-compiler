#! /usr/bin/env perl
# https://github.com/rurban/perl-compiler/issues/113
# CC: recursive binarytrees. The lexical of for (my $i=...;;) was cleared
# by the special unstack before the loop.
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 3;
use Config;

ctest(1, '^4 6 $', "CC", "cccode113i", <<'EOF', "CC for (my \$i=..;;) init #113");
for (my $d = 4; $d <= 6; $d += 2) { print "$d " }
EOF

ctest(2, '^ARRAY 7 ARRAY 15 $', "CC", "cccode113i", <<'EOF', "CC recursion #113");
sub bt {
  my ($value, $depth) = @_;
  return $value unless $depth;
  my $value2 = $value * 2; $depth--;
  [ bt($value2-1, $depth), bt($value2, $depth), $value ];
}
sub cnt { my $t = shift; ref $t ? 1 + cnt($t->[0]) + cnt($t->[1]) : 0 }
for (my $depth = 3; $depth <= 4; $depth++) {
  my $t = bt(0, $depth);
  print ref($t), " ", cnt($t), " ";
}
EOF

my $bits = 8 * $Config{ivsize};
ctest(3, "^$bits\$", "CC", "cccode113i", <<'EOF', "CC unsigned >>= in for (my \$i=~0;;)");
my $bits = 0; for (my $i = ~0; $i; $i >>= 1) { ++$bits; }; print $bits
EOF
