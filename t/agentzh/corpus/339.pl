our @r; sub f { for my $i (1..3) { push @r, $i; goto DONE if $i == 2 } DONE: push @r, "d"; "ok" } BEGIN { push @r, f() } print "@r\n";
