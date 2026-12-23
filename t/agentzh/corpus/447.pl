use Hash::Util qw(lock_keys); our %reg; BEGIN { %reg = (a => 1); lock_keys(%reg, qw(a b c)) } my $r = eval { $reg{c} = 3; 1 } ? "c-ok" : "c-died"; print join(",", sort keys %reg), " $r\n";
