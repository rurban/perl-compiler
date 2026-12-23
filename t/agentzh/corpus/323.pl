package T; sub TIEHANDLE { bless [], shift } sub READLINE { "t\n" }
package main; tie *DATA, "T"; print scalar <DATA>; print "end\n";
__DATA__
x
