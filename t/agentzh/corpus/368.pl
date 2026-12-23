package Foo; sub f { (caller(0))[3] } package main; use B (); our ($r, $h); BEGIN { *Alias:: = \%Foo::; $r = \&Foo::f; $h = \%Foo::; delete $main::{"Foo::"} } BEGIN { delete $h->{f} }
my $st = B::svref_2object($r)->GV->STASH;
print $r->(), " ", (${$st} == ${B::svref_2object(\%Alias::)} ? 1 : 0), (\%Alias:: == $h ? 1 : 0), (exists $main::{"Foo::"} ? 1 : 0), " ", join(",", sort keys %Alias::), "\n";
