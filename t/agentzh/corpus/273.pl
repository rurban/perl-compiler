our ($t, $u, $n);
BEGIN { $t = "\x{263A}\x{263A}xyz\x{263A}z"; $t =~ /xy/g;
        $u = "\x{263A}ab"; $u =~ /\G/g; }
my @r; while ($t =~ /(z)/g) { push @r, pos($t) }
while ($u =~ /\G/g) { last if ++$n > 3 }
print "p=@r n=", $n || 0, " q=", defined pos($u) ? pos($u) : "u", "\n";
