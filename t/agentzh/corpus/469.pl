# A glob stub in a B class that shadows nothing stays as the program made it beside the inherited methods
use B (); BEGIN { my $r = \&B::UNOP::zork }
my $k = ref \$B::UNOP::{zork};
my $o = B::svref_2object(sub { 1 })->ROOT;
print "d $k ", (eval { $o->zork; 1 } ? "called" : $@ =~ /^Undefined subroutine &B::UNOP::zork called/ ? "undefined" : $@ =~ /^Can.t locate object method/ ? "nomethod" : "other"), " ", $o->name, "\n";
