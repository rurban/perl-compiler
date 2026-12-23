our ($n, $f);
BEGIN { $^I = ".bak"; $_ = 'seed'; $n = 7; my $s = "$n"; }
use Tie::Array;
my $regex; { package Some; sub Is_q { sprintf '%x', ord 'q' } $regex = qr/\p{Is_q}/; }
tie my @a, 'Tie::StdArray'; @a = (1,2); push @a, scalar(@a);
print 'q' =~ $regex ? "P" : "p", "-$_-$^I-<$n>", $n+0, "-@a"
