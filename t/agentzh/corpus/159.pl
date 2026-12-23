"hello world" =~ /(w)(o)r/;
print "c0:", ${^CAPTURE}[0], " c1:", ${^CAPTURE}[1], " n:", scalar(@{^CAPTURE});
