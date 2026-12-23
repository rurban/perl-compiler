use feature 'class'; no warnings 'experimental::class';
class P { field $a :param; method a { $a } }
class K :isa(P) { field $b :param; method b { $b } }
my $k = K->new(a=>1, b=>2);
print q(ok) if $k->a == 1 and $k->b == 2 and $k->isa(q(P)) and ref $k eq q(K);
