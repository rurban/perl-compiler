package HD; sub new { bless {}, shift } sub DESTROY { print "x" }
package main;
our @hd = (HD->new, HD->new);
our %hd = (k => HD->new);
$main::hdg = HD->new;
print "ok";
