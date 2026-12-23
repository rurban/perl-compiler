# STDIN opened for reading and appending (+>>) in a BEGIN block is that file at run time, where the open left it, as perl does
use warnings; my $f; BEGIN { $f = "$0.tmp"; open my $i, ">", $f or die "open: $!"; print $i "a\n"; close $i; open STDIN, "+>>", $f or die "open: $!"; open my $o, ">>", $f or die "open: $!"; print $o "b\n"; close $o }
my $w = ""; local $SIG{__WARN__} = sub { $w .= $_[0] =~ /^Filehandle STDIN opened only for output/ ? "w" : "x" };
my @a = stat STDIN; my @b = stat $f; my $same = (@a and @b and $a[0] == $b[0] and $a[1] == $b[1]) ? 1 : 0;
my $l = <STDIN>; my $p = print STDIN "r\n"; close STDIN; my $s = -s $f; unlink $f;
print "same=$same l=", (defined $l ? ($l eq "a\n" ? "a" : $l eq "b\n" ? "b" : "o") : "u"), " w=$w p=", ($p ? 1 : 0), " s=$s\n";
