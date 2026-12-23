use Fcntl (); use Scalar::Util ();
our $h;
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
my $w = \&Bar::m; Scalar::Util::weaken($w);
print defined &Bar::m ? 1 : 0, (\&Bar::m == *{$h->{f}}{CODE} ? 1 : 0), Fcntl::S_ISREG(0100000) ? 1 : 0;
undef *Bar::m; undef *{$h->{f}};
for my $i (1) { }
print defined $w ? 1 : 0, "\n";
