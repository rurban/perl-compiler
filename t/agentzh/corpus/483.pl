# An eval name a BEGIN block kept as a value is the one perl gives, and so are a caller and a die message read in such an eval
my ($n, $c, $d); BEGIN { $n = eval q{ __FILE__ }; $c = eval q{ sub cf { (caller(0))[1] } cf() }; eval q{ die "x" }; $d = $@ }
my $m = eval q{ __FILE__ };
print join(" ", map { /\(eval (\d+)\)/ ? $1 : "x" } $n, $c, $d, $m), "\n";
