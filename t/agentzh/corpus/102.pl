use feature 'class'; no warnings 'experimental::class';
class Foo { field $x :param; field @l }
my $o; BEGIN { $o = Foo->new(x=>42) } print q(ok), ref $o;
