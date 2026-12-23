use Scalar::Util ();
my ($r, $w);
{ my $x; BEGIN { my $s = "abcdef"; $x = \substr($s,1,2); $w = $x; Scalar::Util::weaken($w); }
  $r = defined($x) ? 1 : 0; $x = 5; }
print "r=$r after=", (defined $w ? 1 : 0), "\n";
