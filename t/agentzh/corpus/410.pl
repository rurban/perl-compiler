use List::Util (); use Sub::Util ();
BEGIN { no warnings; *List::Util::first = \&List::Util::max; Sub::Util::set_subname("List::Util::first", \&List::Util::max); *Bar::m = \&List::Util::max; delete $main::{"List::"} }
print Bar::m(1, 3, 2), "\n";
