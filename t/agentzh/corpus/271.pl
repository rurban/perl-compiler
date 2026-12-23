use Scalar::Util ();
our (@ct, %ch, $cs);
BEGIN { @ct = (qr/^a/i); %ch = (k => qr/^b/); $cs = qr/^c/ }
for my $r ($ct[0], $ch{k}, $cs) {
  print ref($r), " ", Scalar::Util::blessed($r) // "undef", " ",
    (UNIVERSAL::isa($r, "Regexp") ? 1 : 0), "\n";
}
