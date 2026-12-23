use List::Util (); my $r; BEGIN { $r = \&List::Util::max; delete $main::{"List::"} } my $v = $List::Util::VERSION; print $r->(3, 1), defined $v ? "d" : "u", "\n";
