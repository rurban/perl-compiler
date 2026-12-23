use Math::BigInt::FastCalc;
use Math::BigInt;
my $x = Math::BigInt->new(2) ** 100;
print "ok" if "$x" eq "1267650600228229401496703205376";
