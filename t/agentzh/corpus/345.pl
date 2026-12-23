package Foo; sub f { "f" } my $v = "c";
package main; our $r = \&Foo::f; our ($b, $c);
BEGIN { $b = \&Foo::f; *Bar::x = \&Foo::f; *O::x = \&Foo::f; $c = do { package Foo; sub { $v } }; delete $main::{"Foo::"} }
print $r->(), $b->(), Bar::x(), O::x(), $c->(), exists $main::{"Foo::"} ? 1 : 0, exists $__ANON__::{f} ? 1 : 0, "\n";
