use feature 'class'; no warnings 'experimental::class';
class Foo { field $a :param = 5; field $d = 40 + 2; method t { join q(,), $a, $d } }
print Foo->new->t, q(,), Foo->new(a => 1)->t;
