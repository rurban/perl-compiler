# A hash stored into after its each began at BEGIN warns at its first run-time each, as perl does
our %h; our @m; BEGIN { %h = (a => 1, b => 2, c => 3); my ($x) = each %h; $h{d} = 4; @m = map { my %x = (a => 1, b => 2, c => 3); my ($y) = each %x; $x{d} = 4; \%x } 1 .. 8 }
my $w = 0; local $SIG{__WARN__} = sub { $w++ if $_[0] =~ /^Use of each\(\) on hash after insertion without resetting hash iterator results in undefined behavior/ };
my $n = 0; while (my ($k) = each %h) { last if ++$n > 50 }
for my $r (@m) { my $c = 0; while (my ($k) = each %$r) { last if ++$c > 50 } $n++ if $c > 50 }
print "w=$w n=", ($n <= 50 ? "ok" : $n), " k=", join(",", sort keys %h), "\n";
