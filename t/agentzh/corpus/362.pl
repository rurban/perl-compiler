my $n; sub MODIFY_CODE_ATTRIBUTES { $n++; return } sub g :Fast { 1 } print "$n\n";
