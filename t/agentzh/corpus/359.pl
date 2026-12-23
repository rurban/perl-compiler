package Foo; sub g { (caller(0))[3] } package main; our $r; BEGIN { *Foo::al = \&Foo::g; $r = \&Foo::al; delete $main::{"Foo::"} } print $r->(), "\n";
