use vars;
use Errno;
my $carp = 0 + defined $Carp::VERSION;
my $errno = 0 + defined $Errno::VERSION;
print "carp=", $carp, " errno=", $errno, " ok";
