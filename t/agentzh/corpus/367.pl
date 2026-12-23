use Sub::Util (); use B ();
package Foo; sub g { "g" } sub f { "f" } package main;
our ($r, $s);
BEGIN { $r = \&Foo::g; $s = \&Foo::f; delete $Foo::{f}; delete $main::{"Foo::"} }
my $anon = sub { B::svref_2object($_[0])->CvFLAGS & B::CVf_ANON() ? 1 : 0 };
print Sub::Util::subname($r), " ", Sub::Util::subname($s), " ", $anon->($r), $anon->($s), "\n";
