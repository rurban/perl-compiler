package T; sub TIEHASH { bless {} } sub FETCH { "fetched-$_[1]" } sub STORE { }
package main;
my ($r, $rf, $d) = (0, "", "");
{ my $x; BEGIN { tie my %h, "T"; $x = \$h{k}; my $f = "$$x"; }
  $rf = ref($x); $d = "$$x"; $r = length($$x); $x = 5; }
print "r=$r ref=$rf d=$d\n";
