sub cs_fop() { 7 }
package CS_DOWN; use constant CS_FOO => 1;
package main;
print "a", (ref($main::{cs_fop}) eq "SCALAR") ? 1 : 0;
print "b", ("$CS_DOWN::{CS_FOO}" =~ /SCALAR/) ? 1 : 0;
print "c", CS_DOWN::CS_FOO(), cs_fop();
