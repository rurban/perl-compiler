BEGIN { undef &Regexp::DESTROY }
my $d;
sub Regexp::DESTROY { $d++ }
use Time::HiRes qw(gettimeofday);
my $x = gettimeofday();
print "d=", (defined $d ? $d : 0), "\n";
