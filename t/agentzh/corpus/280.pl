our $q; BEGIN { $q = qr/^\P{L}/ }
print ref($q), " ", ("1" =~ $q ? 1 : 0), "\n";
$$q = "plain";
print "q:", ($$q eq "plain" ? 1 : 0), " ", ref($q), "\n";
