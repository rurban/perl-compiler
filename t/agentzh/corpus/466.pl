# A forward declaration of a method a B class inherits, sub B::UNOP::name;, does not stop the compile and stays a placeholder
use B (); sub B::UNOP::name;
my $k = ref \$B::UNOP::{name};
my $o = B::svref_2object(sub { 1 })->ROOT;
print "a $k ", (eval { $o->name; 1 } ? "called" : $@ =~ /^Undefined subroutine &B::UNOP::name called/ ? "undefined" : "other"), "\n";
