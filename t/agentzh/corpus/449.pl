BEGIN { select STDERR } my $s = select(STDOUT); print "$s\n";
