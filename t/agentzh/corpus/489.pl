# A qr'' a BEGIN block built naming a charnames alias compiles at start-up under its statement's %^H
our $re; BEGIN { use charnames ":alias" => { e_ACUTE => "LATIN SMALL LETTER E WITH ACUTE" }; $re = qr'\N{e_ACUTE}' } print "\x{e9}" =~ $re ? "ok\n" : "no\n";
