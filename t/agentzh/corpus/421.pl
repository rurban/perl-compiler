BEGIN { eval q{ sub Carp::zz { 7 } 1 } or die $@ } my $z = 0; Carp::zz() if $z; print Carp::zz(), defined &Carp::zz ? 1 : 0, exists $INC{"Carp.pm"} ? 1 : 0, "\n";
