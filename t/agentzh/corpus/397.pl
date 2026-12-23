use Fcntl (); use B ();
our $g;
BEGIN {
  require DynaLoader;
  my ($so) = grep { m{/Fcntl\.\w+$} } @DynaLoader::dl_shared_objects;
  my $lib = DynaLoader::dl_load_file($so, 0) or die "no lib";
  my $sym = DynaLoader::dl_find_symbol($lib, "boot_Fcntl") or die "no sym";
  DynaLoader::dl_install_xsub("Gone::f", $sym);
  *Bar::m = \&Gone::f;
  $g = \*Gone::f;
  delete $main::{"Gone::"};
  delete $Fcntl::{bootstrap};
}
my $cg = B::svref_2object(\&Bar::m)->GV;
print $cg->NAME, " ", (ref $cg->STASH eq "B::SPECIAL" ? 1 : 0), " ", *{$g}{PACKAGE}, " ", (\&Bar::m == *{$g}{CODE} ? 1 : 0), Fcntl::S_ISREG(0100000) ? 1 : 0, "\n";
