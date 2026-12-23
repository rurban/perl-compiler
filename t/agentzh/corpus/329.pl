BEGIN { $main::{Q} = *_ } $_ = "u"; print ref(\$main::{Q}), " ", ${*{$main::{Q}}{SCALAR}}, "\n";
