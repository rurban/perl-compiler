my $p = $$;
print +($p =~ /^[1-9][0-9]*$/ and kill(0, $p)) ? "ok" : "no", "\n";
