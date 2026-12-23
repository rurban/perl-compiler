my $qr; BEGIN { $qr = qr/(??{ "x" })/ }
print "x" =~ /^$qr$/ ? "ok" : "nok";
