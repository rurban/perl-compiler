{ package T; sub TIEHANDLE { bless [] } sub PRINT { 1 } } BEGIN { tie *FH, "T" } my $n = print FH "x"; print "n=$n ", (tied *FH ? "tied" : "untied"), "\n";
