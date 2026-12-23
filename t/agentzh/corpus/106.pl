use feature 'class'; no warnings 'experimental::class';
class Foo { field $x :param; method get { $x } }
my $o = Foo->new(x=>7); print q(ok) if ref $o eq q(Foo) and $o->get == 7;
