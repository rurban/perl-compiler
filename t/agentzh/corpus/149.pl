use feature "lexical_subs", "state"; no warnings;
my ($x, $y);
{ our sub cn() { 42 }
  $x = cn;
  package bar;
  $y = cn;
}
sub mk { sub { state sub s1; state sub s2 { \&s1 } sub s1 { \&s2 }
    return \&s1 if @_;
    print "q", (s1() == \&s2 && s2() == \&s1) ? 1 : 0; return; } }
my $s = mk(); &$s;
print "r", (mk()->(0) != &$s(0) && &$s(0) == &$s(0)) ? 1 : 0;
my sub z;
BEGIN { eval q(sub z {4}) }
print "z", z(), "-$x$y";
