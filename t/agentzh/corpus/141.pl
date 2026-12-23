use feature "lexical_subs"; no warnings;
my sub c () { 42 }
my sub f { 1 + $_[0] }
BEGIN { *main::aliased = \&f; }
my sub outer;
sub outer { my $x = 3; my sub inner { eval q($x) } inner() }
my sub stub;
my sub stub { 45 }
use constant K => 7;
print "c",c(),"f",f(1),"a",aliased(2),"o",outer(),"s",stub(),"k",K, exists &main::c ? "-leak" : "";
