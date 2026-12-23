BEGIN { $Foo::x = 5; $main::{x} = *Foo::x; $Qux::z = 3; $main::{z} = *Qux::z; $Bar::v = 7; $main::{Q} = *Bar::v; $Baz::y = 9; $main::{y} = *Baz::y; delete $main::{"Baz::"} }
print "$main::x ${ $main::{z} } $main::Q ${ $main::{y} } ", join("", map { ref(\$main::{$_}) eq "GLOB" ? 1 : 0 } qw(x z Q y)), "\n";
