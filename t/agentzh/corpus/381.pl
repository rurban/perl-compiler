package Gone; our $x = 1; sub g { $x }
package main;
use Sub::Util (); use B ();
our $h;
use Fcntl ();
BEGIN {
  require DynaLoader;
  my ($so) = grep { m{/Fcntl\.\w+$} } @DynaLoader::dl_shared_objects;
  my $lib = DynaLoader::dl_load_file($so, 0) or die "no lib";
  my $sym = DynaLoader::dl_find_symbol($lib, "boot_Fcntl") or die "no sym";
  DynaLoader::dl_install_xsub("Gone::f", $sym);
  *Bar::m = \&Gone::f;
  $h = \%Gone::;
  delete $main::{"Gone::"};
  delete $Fcntl::{bootstrap};
}
print Sub::Util::subname(\&Bar::m), " ", (\&Bar::m == *{$h->{f}}{CODE} ? 1 : 0), Fcntl::S_ISREG(0100000) ? 1 : 0, (B::svref_2object(\&Bar::m)->CvFLAGS & B::CVf_ANON() ? 1 : 0), "\n";
