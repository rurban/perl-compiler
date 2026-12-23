# A BEGIN-time read of STDIN opened read-append (+>>) after a seek is counted in $., as perl counts it
my $f; BEGIN { $f = "$0.tmp"; open my $i, ">", $f or die "open: $!"; print $i "z\n"; close $i; open STDIN, "+>>", $f or die "open: $!"; open my $w, ">>", $f or die "open: $!"; print $w "a\nb\n"; close $w; seek STDIN, 0, 0; my $l = <STDIN> }
my $l = <STDIN>; my $n = $.; close STDIN; unlink $f; print defined $l ? ($l eq "a\n" ? "a" : "o") : "u", " $n\n";
