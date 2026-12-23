# A BEGIN-time read of STDIN reopened from a file counts in $., as perl's line count does at run time
my $f; BEGIN { $f = "$0.in"; open my $W, ">", $f or die "w: $!"; print $W "l1\nl2\nl3\n"; close $W; open STDIN, "<", $f or die "open: $!"; my $first = <STDIN> }
my $l = <STDIN>; my $n = $.; unlink $f;
chomp $l; print "got:$l n=$n\n";
