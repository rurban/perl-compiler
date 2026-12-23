use List::Util (); BEGIN { *Bar::m = \&List::Util::max; delete $main::{"List::"} } print Bar::m(1, 3, 2), "\n";
