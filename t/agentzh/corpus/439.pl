package Foo; sub bar { (caller(0))[3] } package main; no strict "refs"; my $c = \&{"Foo::bar"}; delete $Foo::{bar}; print $c->(), "\n";
