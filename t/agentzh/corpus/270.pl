use List::Util ();
use Scalar::Util ();
our ($f, $g, $h, $w);
BEGIN { $f = 7; $f = "$f"; $f = \&List::Util::sum;
        $g = 8; $g = "$g"; $g = \&List::Util::sum;
        $h = "x"; $h =~ /x/g; $h = \&List::Util::sum;
        $w = 9; $w = "$w"; $w = \&List::Util::max; Scalar::Util::weaken($w); }
my $r = $f->(1, 2) . "," . $g->(3, 4) . "," . $h->(5, 6);
undef $f; undef $g; undef $h;
print "$r,", List::Util::sum(7, 8), ",", (Scalar::Util::isweak($w) ? "weak" : "strong"), ",", $w->(2, 9), "\n";
