# STDOUT opened onto a file and closed again in a BEGIN block stays closed
my $f; BEGIN { $f = "$0.tmp"; open STDOUT, ">", $f or die "open: $!"; close STDOUT }
my $p = print "x\n"; my $n = fileno STDOUT; my $s = -s $f;
unlink $f;
print STDERR "p=", ($p ? 1 : 0), " n=", (defined $n ? $n : "u"), " s=", (defined $s ? $s : "u"), "\n";
