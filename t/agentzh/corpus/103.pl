use feature 'class'; no warnings 'experimental::class';
class Foo { field $x :param; method get { $x } method double { $x * 2 } }
my $o; BEGIN { $o = Foo->new(x=>21) } print $o->get, q(,), $o->double;
