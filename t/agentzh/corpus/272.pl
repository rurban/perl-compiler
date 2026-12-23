our ($r1, $r2);
BEGIN { my $q = qr/^x(\d+)/; $r1 = $q; $r2 = $q }
undef $r1;
print "x42" =~ $r2 ? "matched:$1\n" : "NO MATCH\n";
