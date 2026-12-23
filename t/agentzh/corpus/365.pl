BEGIN { no warnings; $ENV{"k\x{100}"} = "v" } no warnings; print join(":", map { defined $_ ? $_ : "undef" } $ENV{"k\x{100}"}, $ENV{"k\xc4\x80"}), "\n";
