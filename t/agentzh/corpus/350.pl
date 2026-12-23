BEGIN { $Foo::x = 5; $main::{x} = *Foo::x; delete $main::{"Foo::"} } print "$main::x ", ref(\$main::{x}), "\n";
