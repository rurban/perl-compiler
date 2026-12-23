package Foo;
use constant CREF => \"somestring";
package main;
print "ok" if ${Foo->CREF} eq "somestring";
