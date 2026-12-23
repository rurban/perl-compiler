use List::Util (); our $o; BEGIN { $o = bless \&List::Util::max, "Obj" } sub Obj::hi { "hi" } print ref $o, " ", $o->(1, 3, 2), " ", $o->hi, " ", ref \&List::Util::max, "\n";
