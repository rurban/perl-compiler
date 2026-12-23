# %ENV and %SIG, whose each a BEGIN block began, go on from there at their first run-time each, as perl does
BEGIN { my ($x) = each %ENV; my ($y) = each %SIG }
my ($ne, $ns) = (0, 0); while (my ($k) = each %ENV) { $ne++ } while (my ($k) = each %SIG) { $ns++ }
print "e=", ($ne == keys(%ENV) - 1 ? "ok" : $ne), " s=", ($ns == keys(%SIG) - 1 ? "ok" : $ns), "\n";
