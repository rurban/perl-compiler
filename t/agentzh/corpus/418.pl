use Fcntl (); use B ();
BEGIN {
  require DynaLoader;
  my ($so) = grep { m{/Fcntl\.\w+$} } @DynaLoader::dl_shared_objects;
  my $lib = DynaLoader::dl_load_file($so, 0) or die "no lib";
  my $sym = DynaLoader::dl_find_symbol($lib, "boot_Fcntl") or die "no sym";
  DynaLoader::dl_install_xsub("B::Zz::f", $sym);
}
my $c = \&B::Zz::f; print defined &$c ? 1 : 0, defined &B::Zz::f ? 1 : 0, "\n";
