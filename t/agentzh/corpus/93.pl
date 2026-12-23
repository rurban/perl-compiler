use feature "class"; no warnings "experimental::class";
class Pt { field $x :param = 5; method x { $x } }
my $p = Pt->new(x => 7);
print $p->x;
print Pt->new->x;
print "ok";
