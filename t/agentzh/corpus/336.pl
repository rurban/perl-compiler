BEGIN { $main::{Q} = *{^R} } $^R = "r"; print ref(\$main::{Q}), " ", ${*{$main::{Q}}{SCALAR}}, "\n";
