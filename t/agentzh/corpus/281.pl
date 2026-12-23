use List::Util; use Scalar::Util ();
our ($f, $g, $c, $d, $w, $v);
BEGIN { $f = \&List::Util::sum; $g = \&List::Util::sum; *main::lmax = \&List::Util::max;
        $c = \&UNIVERSAL::can; $d = \&UNIVERSAL::can;
        $w = \&List::Util::min; Scalar::Util::weaken($w);
        $v = 1.5; $v = "$v"; $v = \&List::Util::maxstr; Scalar::Util::weaken($v) }
undef $f; undef $g; undef $c; undef $d;
print List::Util::sum(3, 4), " ", &Internals::SvREFCNT(\&List::Util::sum), " ",
  lmax(3, 4), " ", &Internals::SvREFCNT(\&List::Util::max), " ",
  (UNIVERSAL::can("main", "nope") ? "x" : "u"), &Internals::SvREFCNT(\&UNIVERSAL::can), " ",
  (Scalar::Util::isweak($w) ? "w" : "s"), &Internals::SvREFCNT(\&List::Util::min), " ",
  (Scalar::Util::isweak($v) ? "w" : "s"), &Internals::SvREFCNT(\&List::Util::maxstr), "\n";
