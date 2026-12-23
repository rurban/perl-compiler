use feature 'class'; no warnings 'experimental::class';
class Foo { field $x; method get { $x } }
eval { Foo->can('get')->(42) }; print q(ok) if $@ =~ /non-instance/;
