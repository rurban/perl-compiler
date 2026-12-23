my @k; for my $v (1,2) { my $x = $v; push @k, sub () { $x } } my @r; for my $v (3,4) { my $y = $v; push @r, \$y; push @k, sub () { $y } } ${$r[0]} = 7; print join(",", map { $_->() } @k), "\n";
