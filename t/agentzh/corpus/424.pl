use Fcntl (); my $r; BEGIN { $r = \&Fcntl::S_ISDIR; delete $main::{"Fcntl::"} } print defined &Fcntl::S_ISREG ? 1 : 0, $r->(0040000) ? 1 : 0, exists $Fcntl::{O_RDONLY} ? 1 : 0, "\n";
