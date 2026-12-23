sub foo {1} BEGIN { () = *{"foo"} } my $c = \&{"foo"}; for my $i (1) { } print &Internals::SvREFCNT(\&$c), " ", foo(), "\n";
