BEGIN { $main::{Q} = *ARGV } @ARGV = ("a", "b"); print ref(\$main::{Q}), " ", "@{*{$main::{Q}}{ARRAY}}", "\n";
