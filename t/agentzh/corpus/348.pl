BEGIN { *CORE::GLOBAL::require = sub { CORE::require($_[0]) } } use XSLoader (); BEGIN { my $f = "DynaLoader.pm"; require $f }
print join("", map { exists $INC{$_} ? 1 : 0 } qw(XSLoader.pm DynaLoader.pm)), defined &XSLoader::load ? 1 : 0, defined &DynaLoader::bootstrap ? 1 : 0, "\n";
