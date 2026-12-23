use feature "try"; no warnings "experimental::try";
my @r;
eval q{sub g { my $x = eval { die "in\n" }; return "s" . ($@ eq "in\n" ? "1" : "0") }};
try { push @r, g() } catch ($e) { push @r, "X" }
try { my $y = eval { die "in2\n" }; push @r, ($@ eq "in2\n" ? "E" : "B") } catch ($e) { push @r, "Y" }
try { require less; push @r, "rq" } catch ($e) { push @r, "RX" }
print join(q{,}, @r), ",ok";
