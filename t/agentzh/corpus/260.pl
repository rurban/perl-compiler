use POSIX;
package Ref; sub new { bless {}, shift } sub hi { print "hi\n" }
package Holder; sub new { bless { r => $_[1] }, $_[0] } sub DESTROY { $_[0]{r}->hi }
package main;
our $r = Ref->new; our $h = Holder->new($r);
print "ok\n";
