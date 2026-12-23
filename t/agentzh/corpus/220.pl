use feature "class"; no warnings "experimental::class";
class P { field $x :param; field @l; field %h;
  method fill { push @l, $x, $x*2; $h{k} = $x+1; $self }
  method show { $x . "/@l/" . join(",", map { "$_=$h{$_}" } sort keys %h) } }
my $o; BEGIN { $o = P->new(x => 5)->fill }
print $o->show;
