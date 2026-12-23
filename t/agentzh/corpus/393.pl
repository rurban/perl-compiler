use Fcntl (); our $r; BEGIN { $r = \&Fcntl::S_ISDIR; delete $Fcntl::{bootstrap}; delete $main::{"Fcntl::"} } print(($r->(0040000) ? 1 : 0), "\n");
