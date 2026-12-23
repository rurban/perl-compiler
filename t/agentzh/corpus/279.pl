my $ok = open(my $fh, "<", "/nonexistent/bc279/x") ? 0 : $!{ENOENT} ? 1 : 0;
print $ok ? "ok\n" : "no\n";
