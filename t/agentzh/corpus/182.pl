my $v = "x";
my $n = 1;
print "xa1" =~ /$v.(??{$n})/ ? "ok" : "nok";
