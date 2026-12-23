my $s = "y";
print "y" =~ /^(??{$s})$/ ? "ok" : "nok";
