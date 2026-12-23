our $o;
use Fcntl (); use Sub::Util ();
BEGIN {
  require DynaLoader;
  my ($so) = grep { m{/Fcntl\.\w+$} } @DynaLoader::dl_shared_objects;
  my $lib = DynaLoader::dl_load_file($so, 0) or die "no lib";
  my $sym = DynaLoader::dl_find_symbol($lib, "boot_Fcntl") or die "no sym";
  DynaLoader::dl_install_xsub("Gone::f", $sym);
  *{"Bar::m"} = \&{"Gone::f"};
  $o = bless \&{"Bar::m"}, "Obj";
  delete $main::{"Gone::"};
  delete $Fcntl::{bootstrap};
}
sub Obj::hi { "hi" }
print ref $o, " ", $o->hi, " ", Fcntl::S_ISREG(0100000) ? 1 : 0, "\n";
