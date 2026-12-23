use B ();
BEGIN { package CS_EXP2; use constant CS_K2 => 5; our @EXPORT_OK = ("CS_K2"); require Exporter; our @ISA=("Exporter"); }
BEGIN { CS_EXP2->import("CS_K2") }
use feature "class"; no warnings "experimental::class";
class MP { field $x :param; field @l; field %h;
  method fill { push @l, $x, $x*2; $h{k} = $x+1; $self }
  method show { $x . "/@l/" . join(",", map { "$_=$h{$_}" } sort keys %h) } }
my $o; BEGIN { $o = MP->new(x => 5)->fill }
my $sv = B::svref_2object(\$main::{CS_K2});
my $pcs = $] >= 5.043008 ? 0x02000000 : 0x8000;
print "a", (ref($main::{CS_K2}) eq "SCALAR") ? 1 : 0;
print "b", ($sv->FLAGS & $pcs) ? 1 : 0;
print "c", CS_K2();
print "d", $o->show;
