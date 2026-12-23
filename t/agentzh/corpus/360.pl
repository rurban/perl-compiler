package Foo; sub f { (caller(0))[3] } package main; our $r; BEGIN { $r = \&Foo::f; delete $Foo::{f} } print $r->(), "\n";
