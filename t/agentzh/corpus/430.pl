use POSIX (); my $c = "POSIX::SigSet"; my $s = $c->new(2); print $s->ismember(2) ? 1 : 0, "\n";
