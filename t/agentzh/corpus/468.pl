# Placeholders in a B class that shadow nothing, sub B::UNOP::zork; and a prototyped twin, stay as the program made them
use B (); sub B::UNOP::zork; sub B::UNOP::zorp($);
my $k = join ",", map { ref \$B::UNOP::{$_} } qw(zork zorp);
my $o = B::svref_2object(sub { 1 })->ROOT;
print "c $k ", join(" ", map { my $m = $_; eval { $o->$m; 1 } ? "called" : $@ =~ /^Undefined subroutine &B::UNOP::$m called/ ? "undefined" : $@ =~ /^Can.t locate object method/ ? "nomethod" : "other" } qw(zork zorp)), " ", (prototype("B::UNOP::zorp") // "none") eq q($) ? "p1" : "p0", " ", $o->name, "\n";
