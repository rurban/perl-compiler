# A pending signal is taken at the next statement and loop round
use POSIX ();
my $got = "";
$SIG{USR1} = sub { $got .= "h" };
my $set = POSIX::SigSet->new(POSIX::SIGUSR1());
POSIX::sigprocmask(POSIX::SIG_BLOCK(), $set);
kill "USR1", $$;
POSIX::sigprocmask(POSIX::SIG_UNBLOCK(), $set);
$got .= "u";
my $n = 0; while ($n < 3) { $n++ }
POSIX::sigprocmask(POSIX::SIG_BLOCK(), $set);
kill "USR1", $$;
my $i = 0;
($i++ or POSIX::sigprocmask(POSIX::SIG_UNBLOCK(), $set)), $got .= "l$i" while $i < 3;
$got .= "e";
print "$got\n";
