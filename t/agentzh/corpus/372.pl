use List::Util (); use Sub::Util ();
our ($k, $r);
BEGIN {
  *main::mx = Sub::Util::set_subname("CcodeRen::mx", \&List::Util::max);
  $r = Sub::Util::set_subname("CcodeRen::rv", \&List::Util::minstr);
  *Baz::s = Sub::Util::set_subname("Gone::mx", \&List::Util::sum); delete $Gone::{x}; delete $main::{"Gone::"};
  *Baz::t = Sub::Util::set_subname("Gone2::mx", \&List::Util::min); delete $main::{"Gone2::"};
  *Baz::u = Sub::Util::set_subname("Kept::mx", \&List::Util::first); $k = \%Kept::; delete $main::{"Kept::"};
}
print join(" ", mx(3, 9, 4), $r->("b", "a"), Baz::s(1, 2), Baz::t(4, 2), Sub::Util::subname(\&mx), Sub::Util::subname($r), Sub::Util::subname(\&Baz::s), Sub::Util::subname(\&Baz::t), Sub::Util::subname(\&Baz::u)), "\n";
