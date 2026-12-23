BEGIN { $main::{Q} = *@ } eval { die "x\n" }; print ref(\$main::{Q}), " ", ${*{$main::{Q}}{SCALAR}};
