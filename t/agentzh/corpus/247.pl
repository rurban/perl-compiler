our $obj; BEGIN { $obj = qr/x/; }
print "ok ", ("xx" =~ $obj ? 1 : 0), "\n";
