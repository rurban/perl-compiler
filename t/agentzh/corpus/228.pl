use feature "class"; no warnings "experimental::class";
require Errno; Errno->import("ENOENT");
class F3 { field $x :param; field @l;
  method fill { push @l, $x; $self }
  method show { "a$x b@l" } }
package HD3; sub new { bless {}, shift } sub DESTROY { print "x" }
package main;
my $o; BEGIN { $o = F3->new(x => 3)->fill }
print $o->show;
undef $o;
our @hd3 = (HD3->new, HD3->new);
$main::hd3g = HD3->new;
my $n = F3->new(x => 5)->fill;
print " ", $n->show;
print " ", ((eval { &ENOENT() } || 0) > 0 ? "e1" : "e0");
print " ok";
