BEGIN { $main::{Q} = *INC } $INC{"Bcq.pm"} = "q"; print ref(\$main::{Q}), " ", ${*{$main::{Q}}{HASH}}{"Bcq.pm"}, "\n";
