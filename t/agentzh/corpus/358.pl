package Foo; sub g { "g" } package main; our $r; BEGIN { *Foo::al = \&Foo::g; $r = \&Foo::al; delete $main::{"Foo::"} } print $r->(), (exists $main::{"__ANON__::"} ? 1 : 0), "\n";
