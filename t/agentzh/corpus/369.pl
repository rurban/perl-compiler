use Fcntl (); use Sub::Util (); use B ();
our $r; BEGIN { $r = \&Fcntl::S_ISDIR; *Bar::m = \&Fcntl::S_ISREG; delete $main::{"Fcntl::"} }
print Sub::Util::subname($r), " ", ($r->(0040000) ? 1 : 0), " ", (B::svref_2object($r)->CvFLAGS & B::CVf_ANON() ? 1 : 0), " ", Sub::Util::subname(\&Bar::m), " ", (Bar::m(0100000) ? 1 : 0), "\n";
