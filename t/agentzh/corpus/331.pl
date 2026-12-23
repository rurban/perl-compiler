BEGIN { $main::{Q} = *STDERR } print ref(\$main::{Q}), " ", (*{$main::{Q}}{IO} == *STDERR{IO} ? 1 : 0), "\n";
