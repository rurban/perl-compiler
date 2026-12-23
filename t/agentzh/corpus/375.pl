BEGIN { our $c = defined &foo ? 1 : 0 } sub foo { 1 } BEGIN { our $d = defined &foo ? 1 : 0 } my $r = \*foo; for my $i (1) { } print &Internals::SvREFCNT($r), "\n";
