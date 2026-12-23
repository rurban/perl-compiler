use Fcntl (); BEGIN { delete $main::{"Fcntl::"}; $main::{"Fcntl::"} = *{"Al::"}; $Al::v = 5 } no strict "refs"; print ${"Fcntl::v"}, "\n";
