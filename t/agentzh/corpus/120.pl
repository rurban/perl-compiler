use feature "try"; no warnings;
package T;
eval q{sub TIESCALAR { bless {}, shift } sub FETCH { my $x = eval { die "m\n" }; return (($@ eq "m\n") ? "F" : "B") }};
package main;
tie my $t, "T";
my @r;
try { push @r, $t } catch ($e) { push @r, "X" }
try { push @r, $t . "" } catch ($e) { push @r, "Y" }
print join(q{,}, @r), ",ok";
