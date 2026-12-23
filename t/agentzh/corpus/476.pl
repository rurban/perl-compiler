# %ENV and %SIG, stored into after their each began at BEGIN, warn at their first run-time each, as perl does
BEGIN { my ($x) = each %ENV; $ENV{CCODE_HVM_NEW} = 1; my ($y) = each %SIG; $SIG{__DIE__} = "DEFAULT" }
my $w = 0; local $SIG{__WARN__} = sub { $w++ if $_[0] =~ /^Use of each\(\) on hash after insertion without resetting hash iterator results in undefined behavior/ };
my $n = 0; while (my ($k) = each %ENV) { last if ++$n > 100000 } while (my ($k) = each %SIG) { last if ++$n > 100000 }
print "w=$w n=", ($n <= 100000 ? "ok" : $n), "\n";
