sub foo { 1 } my $r = \*foo; for my $i (1) { } print &Internals::SvREFCNT($r), "\n";
