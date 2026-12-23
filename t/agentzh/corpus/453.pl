# A bigint literal used as an index numifies at run time
use bigint;
my @a = (10, 20, 30); my $r = \@a; my %st = (hi => [5, 6, 7]); my $st = \%st;
my $x = 3 * 4 + 2; my $c = (2 < 3) ? 1 : 0; my $d = ($x == 14) ? 1 : 0;
print join(" ", $r->[1], $st->{hi}[2], $a[2], $x, 2 ** 70, $c, $d), "\n";
