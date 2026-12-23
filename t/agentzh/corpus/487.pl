# A BEGIN-time read of STDIN opened read-write (+>) is counted in $., as perl counts it
my $f; BEGIN { $f = "$0.tmp"; open STDIN, "+>", $f or die "open: $!"; open my $w, ">>", $f or die "open: $!"; print $w "a\nb\n"; close $w; my $l = <STDIN> }
my $l = <STDIN>; my $n = $.; close STDIN; unlink $f; print defined $l ? ($l eq "b\n" ? "b" : "o") : "u", " $n\n";
