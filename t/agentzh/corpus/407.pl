use warnings;
my $w = 0; $SIG{__WARN__} = sub { $w++ };
my ($u, $y, $q, @r);
sub f { 1 }
{ no warnings; $y = "a" . $u; }
push @r, $w; $w = 0;
sub mid { my $z; { no warnings; $y = "a" . $z; } $q = "b" . $z; 1 }
mid(); push @r, $w; $w = 0;
sub lp { my $z; for my $i (1, 2) { $q = "c" . $z; no warnings; $y = "d" . $z; } 1 }
lp(); push @r, $w; $w = 0;
sub dob { my $z; $q = do { no warnings; $y = 1; 2 } . f() . $z; 1 }
dob(); push @r, $w; $w = 0;
print join("", @r), "\n";
