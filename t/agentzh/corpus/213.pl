use B ();
BEGIN { package CS_EXP; use constant CS_K => 5; our @EXPORT_OK = ("CS_K"); require Exporter; our @ISA=("Exporter"); }
BEGIN { CS_EXP->import("CS_K") }
my $sv = B::svref_2object(\$main::{CS_K});
my $pcs = $] >= 5.043008 ? 0x02000000 : 0x8000;
print "a", (ref($main::{CS_K}) eq "SCALAR") ? 1 : 0;
print "b", ($sv->FLAGS & $pcs) ? 1 : 0;
print "c", CS_K();
