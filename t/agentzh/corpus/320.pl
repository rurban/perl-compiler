use constant K => 5; use Scalar::Util (); our ($r, $w, $s, $t);
BEGIN { $r = \&K; $w = \&K; Scalar::Util::weaken($w); $t = "str"; $t = \&K; Scalar::Util::weaken($t) }
package P; use constant K => 7; package main;
BEGIN { $s = "str"; $s = \&P::K }
{ no warnings; *main::K = sub () { 6 }; *P::K = sub () { 8 } }
print defined $w ? "kept" : "gone", " ", $r->(), " ", $s->(), " ";
undef $r; for my $i (1) { }
print defined $w ? "kept" : "gone", " ", defined $t ? "kept" : "gone", "\n";
