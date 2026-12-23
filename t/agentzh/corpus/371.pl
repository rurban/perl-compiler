use List::Util (); use Sub::Util (); BEGIN { *main::mx = Sub::Util::set_subname("CcodeRen::mx", \&List::Util::max) } print join(" ", mx(3, 9, 4), Sub::Util::subname(\&mx)), "\n";
