use List::Util (); use Sub::Util (); BEGIN { *Bar::m = Sub::Util::set_subname("List::Util::min", \&List::Util::max); delete $main::{"List::"} } print Bar::m(1, 3, 2), "\n";
