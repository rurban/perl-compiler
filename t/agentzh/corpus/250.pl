package TA; sub TIEARRAY { bless {} } sub FETCH { "a-$_[1]" } sub STORE { } sub FETCHSIZE { 3 }
package main;
my ($r, $rf, $d) = (0, "", "");
{ my $x; BEGIN { tie my @a, "TA"; $x = \$a[1]; my $f = "$$x"; }
  $rf = ref($x); $d = "$$x"; $r = length($$x); $x = 5; }
print "r=$r ref=$rf d=$d\n";
