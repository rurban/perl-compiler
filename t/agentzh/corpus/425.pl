use POSIX (); my $s = POSIX::SigSet->new(2); print $s->ismember(2) ? 1 : 0, "\n";
