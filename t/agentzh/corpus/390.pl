use List::Util (); BEGIN { *Bar::m = \&List::Util::max; bless \&Bar::m, "Obj"; delete $main::{"List::"} } sub Obj::hi { "hi" } print ref \&Bar::m, " ", Bar::m(1, 3, 2), " ", (\&Bar::m)->hi, "\n";
