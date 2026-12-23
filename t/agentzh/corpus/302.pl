our ($p, $q, $r, $s, $t, $u); BEGIN { $p = "1_0"; $q = "2_0"; $r = "abc"; $s = "abcdef"; $t = "e_"; $t .= "f"; $u = "g_h" }
$p =~ s/_//; $q =~ tr/_//d; chop $r; substr($s, 1, 2) = "X"; $t =~ s/_//;
my @c = ($u); my %h = (k => $u); $c[0] =~ s/_//; $h{k} =~ tr/_//d;
print "$p $q $r $s $t $c[0] $h{k} ", length($u), "\n";
