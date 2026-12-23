use utf8; package T; sub TIEHANDLE { bless [], shift } sub READLINE { "t\n" } sub CLOSE { print "CLOSE\n" }
package ʑ; sub rd { scalar <DATA> }
package main; tie *{"\x{291}::DATA"}, "T"; print ʑ::rd(); print "end\n";
package ʑ;
__DATA__
x
