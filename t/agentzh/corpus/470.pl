# STDIN opened from a file in a BEGIN block is what the program reads, from where the compile left it
my $f; BEGIN { $f = "$0.in"; open my $W, ">", $f or die "w: $!"; print $W "l1\nl2\nl3\n"; close $W; open STDIN, "<", $f or die "open: $!"; my $first = <STDIN> }
my $l = <STDIN>; my $m = <STDIN>; unlink $f;
chomp($l, $m); print "got:$l:$m\n";
