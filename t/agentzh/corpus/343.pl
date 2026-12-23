our $fh; BEGIN { open $fh, "<", \"m\n" or die }
my $xs = defined &{"PerlIO::scalar::bootstrap"} ? 1 : 0;
print scalar(<$fh>), (exists $INC{"PerlIO.pm"} ? 1 : 0) == $xs ? 1 : 0, (exists $INC{"PerlIO/scalar.pm"} ? 1 : 0) == $xs ? 1 : 0, "\n";
