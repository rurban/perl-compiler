BEGIN { *CORE::GLOBAL::time = sub () { 42 } } my $n = join "::", "CO" . "RE", "GLOBAL", "ti" . "me"; print +(defined &$n ? "d" : "u"), " ", eval("ti" . "me"), "\n";
