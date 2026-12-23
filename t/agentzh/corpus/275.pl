our ($m, $w);
BEGIN { $m = qr/^a/m; $w = qr/^w/ }
print ref($m), " ", ("xa\na" =~ $m ? 1 : 0), "\n";
$$w = "plain";
print "w:$$w ", ref($w), "\n";
