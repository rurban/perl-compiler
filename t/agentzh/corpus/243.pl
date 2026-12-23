my $r = 0;
{ my $x; BEGIN { my $s = "abcdef"; $x = \substr($s,1,2); my $f = "$$x"; }
  $r = defined($x) ? length($$x) : 0; $x = 5; }
print "r=$r\n";
