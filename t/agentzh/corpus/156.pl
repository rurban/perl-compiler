BEGIN { $^H{bc_test_a} = "va"; $^H{bc_test_b} = "vb"; $^H{bc_test_c} = 42; }
sub h { my $hr = (caller(0))[10]; print join(",", map { $_ . "=" . $hr->{$_} } sort grep { /^bc_test/ } keys %$hr); }
h();
