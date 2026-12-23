sub z { List::Util::max(@_) } use List::Util (); BEGIN { *Bar::m = \&List::Util::max; delete $List::Util::{max} } print Bar::m(1, 3, 2), " ", (defined &List::Util::max ? 1 : 0), "\n";
