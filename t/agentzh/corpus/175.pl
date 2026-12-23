our $fh;
BEGIN { my $s = "aa\nbb\n"; open $fh, '+<', \$s or die; my $x = <$fh> }
my $l = <$fh>; $l =~ s/\n//;
print $fh "cc\n";
seek($fh, 0, 0);
my $all = join "", <$fh>; $all =~ s/\n/-/g;
print $l, ":", $all;
