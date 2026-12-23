# A BEGIN-time string eval names its code by the number perl gives it, and so does a run-time one after it
sub g { (caller(0))[1] }
BEGIN { eval q{ sub f { g() } sub w { warn "w" } 1 } or die $@ }
BEGIN { eval q{ sub h { g() } 1 } or die $@ }
my $e = eval q{ __FILE__ };
local $SIG{__WARN__} = sub { print $_[0] =~ /at \(eval (\d+)\) line 1\.$/ ? "w$1\n" : "wx\n" };
w();
print join(" ", map { /^\(eval (\d+)\)\z/ ? "e$1" : "x" } f(), h(), $e), "\n";
