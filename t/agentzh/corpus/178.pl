my $qr = qr/(??{ "x" })/;
print "x" =~ /^$qr$/ ? "ok" : "nok";
