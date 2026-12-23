BEGIN { binmode STDOUT, ":utf8"; binmode STDERR, ":perlio" } print join(",", PerlIO::get_layers(STDOUT)), " ", join(",", PerlIO::get_layers(STDERR)), "\n";
