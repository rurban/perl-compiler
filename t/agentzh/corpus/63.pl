use feature "try"; no warnings "experimental::try";
my @r;
my $ok = eval q{ my $x = "0"; try { die "s\n" } catch ($e) { $x = "1" } $x };
my $bad = (!defined $ok or $ok ne "1" or $@ ne q{});
push @r, (defined $ok ? $ok : "undef"), ($@ eq q{} ? "noerr" : "err");
print join(q{,}, @r), ",ok";
exit 1 if $bad;
