# STDOUT opened onto a file in a CHECK block is what the program prints into
my $f; CHECK { $f = "$0.tmp"; open STDOUT, ">", $f or die "open: $!" }
print "x\n";
close STDOUT;
open my $F, "<", $f or die "read: $!";
my $t = join "", <$F>; close $F; unlink $f;
print STDERR $t eq "x\n" ? "ok\n" : "nok\n";
