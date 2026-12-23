use feature "lexical_subs", "state"; no warnings;
sub combo { my $n = shift; "c" . $n }
my sub lx { combo(0) }
my $r0 = ref($main::{combo});
my $d = lx();
my $e = eval 'combo(1)';
eval q(sub combo { "r" . $_[0] });
my $f = combo(2);
my $x = 9223372036854775806; ++$x; ++$x;
print "$r0-$d-$e-$f-", ($x > 0 ? "ok" : "wrap");
