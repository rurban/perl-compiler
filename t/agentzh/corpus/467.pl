# A glob stub of a method a B class inherits, made by a BEGIN block, does not stop the compile and stays a stub
use B (); BEGIN { my $r = \&B::UNOP::name }
my $k = ref \$B::UNOP::{name};
my $o = B::svref_2object(sub { 1 })->ROOT;
print "b $k ", (eval { $o->name; 1 } ? "called" : $@ =~ /^Undefined subroutine &B::UNOP::name called/ ? "undefined" : "other"), " ", defined &B::UNOP::name ? 1 : 0, "\n";
