our ($n, $r1, $r2);
BEGIN { my $q = qr/a(?{ $n++ })b/; $r1 = $q; $r2 = $q }
my $same = $r1 == $r2 ? 1 : 0;
undef $r1;
print ref($r2), " ", $same, " ", ("xab" =~ $r2 ? 1 : 0), " n=", $n || 0, "\n";
