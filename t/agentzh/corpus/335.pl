BEGIN { $main::{Q} = *{^H} } $^H = 85; print ref(\$main::{Q}), " ", ${*{$main::{Q}}{SCALAR}}, "\n";
