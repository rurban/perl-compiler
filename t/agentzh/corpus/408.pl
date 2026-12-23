use Fcntl ();
BEGIN {
  require DynaLoader;
  my ($so) = grep { m{/Fcntl\.\w+$} } @DynaLoader::dl_shared_objects;
  my $lib = DynaLoader::dl_load_file($so, 0) or die "no lib";
  my $sym = DynaLoader::dl_find_symbol($lib, "boot_Fcntl") or die "no sym";
  DynaLoader::dl_install_xsub("Gone::f", $sym);
}
my $c = \&Gone::f; print defined &$c ? 1 : 0, defined &Gone::f ? 1 : 0, ($c == \&Fcntl::bootstrap ? 1 : 0), "\n";
