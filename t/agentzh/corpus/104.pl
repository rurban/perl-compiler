use feature 'class'; no warnings 'experimental::class';
class Foo { method cls { __CLASS__ } method seven { 7 } }
my $o; BEGIN { $o = Foo->new } print $o->cls, $o->seven;
