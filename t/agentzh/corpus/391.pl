use List::Util (); BEGIN { @Kid::ISA = ("Par"); *Par::m = \&List::Util::max; my $x = Kid->m(1, 2) } print defined &Kid::m ? 1 : 0, Kid->m(1, 5), "\n";
