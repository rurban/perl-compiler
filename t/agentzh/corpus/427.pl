BEGIN { require XSLoader; XSLoader::load("List::Util") } my $r; BEGIN { $r = \&List::Util::max; delete $main::{"List::"} } print $r->(3, 1), "\n";
