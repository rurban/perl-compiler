use utf8;
binmode(STDOUT, ":utf8");
my $s = "ü";
my $ä = "x";
print "ü" =~ /^(??{$s})$/ ? "ok" : "nok";
print ";", "x" =~ /^(??{$ä})$/ ? "ok" : "nok";
