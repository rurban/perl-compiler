INIT { print "a" }
our $h;
use Fcntl ();
BEGIN {
  require DynaLoader;
  my ($so) = grep { m{/Fcntl\.\w+$} } @DynaLoader::dl_shared_objects;
  my $lib = DynaLoader::dl_load_file($so, 0) or die "no lib";
  my $sym = DynaLoader::dl_find_symbol($lib, "boot_Fcntl") or die "no sym";
  DynaLoader::dl_install_xsub("Gone::INIT", $sym);
  $h = \%Gone::;
  delete $main::{"Gone::"};
  delete $Fcntl::{bootstrap};
}
INIT { print "b" }
print Fcntl::S_ISREG(0100000) ? 1 : 0, "\n";
