use Scalar::Util ();
our ($m, $w, $p);
BEGIN { $m = qr/^a/m; $w = $m; Scalar::Util::weaken($w); $p = qr/^p/m; pos($$p) = 1 }
print ref($m), " ", (Scalar::Util::isweak($w) ? 1 : 0), " ", ("xa\na" =~ $m ? 1 : 0), " ", (defined pos($$p) ? pos($$p) : "u"), "\n";
