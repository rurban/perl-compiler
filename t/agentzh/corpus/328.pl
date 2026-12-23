BEGIN { $main::{Q} = *ENV } $ENV{BCQ} = "e"; print ref(\$main::{Q}), " ", ${*{$main::{Q}}{HASH}}{BCQ}, "\n";
