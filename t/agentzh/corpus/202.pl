my $TAG = "foo:bar";
use overload '""' => sub {$TAG};
my $o = bless [];
my ($one) = $o =~ /(.*)/g;
print "$one/$o\n";
