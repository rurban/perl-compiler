BEGIN { require strict; our $x = 5; delete $main::{x} } our $x = 6; print "$x ", (exists $main::{x} ? 1 : 0), "\n";
