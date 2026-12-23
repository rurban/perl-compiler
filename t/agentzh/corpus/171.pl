our ($fh, $first);
BEGIN { my $s = "l1\nl2\n"; open $fh, '<', \$s or die; $first = <$fh> }
my $all = $first . <$fh> . "z"; $all =~ s/\n/-/g; print $all;
