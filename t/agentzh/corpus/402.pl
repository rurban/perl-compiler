use Carp ();
sub Carp::mine { "mine" }
sub O::mine2 { "o" }
{ package Carp; our $cv = 7; }
#line 100 "virtual.pl"
my @n = ("Carp::mine", "O::mine2");
print join(" ", (map { defined &$_ ? &$_() : "undef" } @n), (defined ${"Carp::cv"} ? ${"Carp::cv"} : "undef"), __FILE__), "\n";
