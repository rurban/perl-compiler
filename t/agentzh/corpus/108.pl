use feature 'class'; no warnings 'experimental::class';
class Foo { field $b :param //= 9; method b { $b } }
print Foo->new(b => undef)->b, Foo->new(b => 2)->b, Foo->new->b;
