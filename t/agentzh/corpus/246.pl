package T; sub TIEHASH { bless {} } sub FETCH { "v-$_[1]" } sub STORE { }
package main;
sub t { return "T-" . join("-", @_) }
my $x; BEGIN { tie my %h, "T"; $x = \$h{k}; my $f = "$$x"; }
sub h { my $c = \&t; @_ = ("$$x", ref($x)); goto &$c; print "BAD"; }
print h(), "\n";
