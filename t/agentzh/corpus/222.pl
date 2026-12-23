use feature "class"; no warnings "experimental::class";
class F2 { field $x :param; field @l; field %h;
  method fill { push @l, $x, $x+1; $h{k} = $x+2; $self }
  method show { "a" . $x . " b@l" . " c" . join("", map { $_ . $h{$_} } sort keys %h) } }
my $o; BEGIN { $o = F2->new(x => 4)->fill }
print $o->show;
undef $o;
print " d", defined($o) ? "no" : "gone";
my $n = F2->new(x => 7)->fill;
print " e", $n->show, " ok";
