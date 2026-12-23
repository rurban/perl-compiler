use Scalar::Util ();
our ($k, $wp, $wi, $wn, $wm);
BEGIN { $k = bless { n => "k" }, "Ob";
  $wp = "s"; $wp = $k; Scalar::Util::weaken($wp);
  $wi = 7; $wi = "$wi"; $wi = $k; Scalar::Util::weaken($wi);
  $wn = 1.5; $wn = "$wn"; $wn = $k; Scalar::Util::weaken($wn);
  $wm = "x"; $wm =~ /x/g; $wm = $k; Scalar::Util::weaken($wm); }
print join(",", map { Scalar::Util::isweak($_) ? $_->{n} : "strong" } $wp, $wi, $wn, $wm), "\n";
undef $k;
print join(",", map { defined($_) ? "live" : "gone" } $wp, $wi, $wn, $wm), "\n";
