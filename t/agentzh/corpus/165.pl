use feature "lexical_subs"; no warnings;
package LM;
my sub quire { qr "cc" }
use overload qr => \&quire;
package main;
print "cc" =~ bless([], LM::) ? "ok" : "nok";
