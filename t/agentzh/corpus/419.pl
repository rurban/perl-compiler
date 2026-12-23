use Fcntl (); use List::Util (); use B ();
BEGIN {
  require DynaLoader;
  my ($so) = grep { m{/Fcntl\.\w+$} } @DynaLoader::dl_shared_objects;
  my $lib = DynaLoader::dl_load_file($so, 0) or die "no lib";
  my $sym = DynaLoader::dl_find_symbol($lib, "boot_Fcntl") or die "no sym";
  DynaLoader::dl_install_xsub("List::Util::Zz::f", $sym, B::svref_2object(\&List::Util::max)->FILE);
}
my $c = \&List::Util::Zz::f; print defined &$c ? 1 : 0, defined &List::Util::Zz::f ? 1 : 0, "\n";
