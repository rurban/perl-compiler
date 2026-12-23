package Foo; sub hi { "hi" } sub DESTROY { print "d\n" unless $^C }
package main;
our $g; BEGIN { $g = bless \*main::G, "Foo" }
print ref($g), " ", $g->hi, "\n";
