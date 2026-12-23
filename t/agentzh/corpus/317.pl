use List::Util (); BEGIN { $main::{u} = \&List::Util::max } print ref($main::{u}) || "none", " ", ref(\$main::{u}), " ", main->can("u") ? main::u(3, 7, 5) : "nocan", "\n";
