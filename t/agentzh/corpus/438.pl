{ package T; sub TIEHANDLE { bless [], shift } sub PRINT { my $s = shift; push @$s, @_; 1 } } BEGIN { tie *STDOUT, "T" } print "x\n"; my $o = tied *STDOUT; untie *STDOUT; print "got:", @$o;
