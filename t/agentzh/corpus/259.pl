our $s; BEGIN { $s = "\x{263A}abc"; my $l = length($s); }
print "len=", length($s), " sub=", (substr($s, 1, 2) eq "ab" ? 1 : 0), "\n";
