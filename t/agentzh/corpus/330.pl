BEGIN { $main::{Q} = *STDIN } print ref(\$main::{Q}), " ", (*{$main::{Q}}{IO} == *STDIN{IO} ? 1 : 0), "\n";
