use IO::File; print exists $INC{"Carp.pm"} ? 1 : 0, defined &Carp::croak ? 1 : 0, "\n";
