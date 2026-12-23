my $r = "";
{ my $x; BEGIN { my $s = "abcdef"; $x = \substr($s,1,2); my $f = "$$x"; }
  $r .= "a"; goto SKIP; $r .= "N"; SKIP: $r .= defined($x) ? length($$x) : 0; $x = 5; }
print "$r\n";
