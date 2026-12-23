our ($re, $cb); sub nn { "n$_[0]" } BEGIN { $re = qr/^b/; $cb = \&nn; }
sub mk { my $n = shift; return sub { $n . $_[0] } }
sub g { my $r = ""; my $l = "LOOP";
  LOOP: for my $w (qw(a b c d)) {
    if ($w =~ $re) { next $l }
    $r .= mk($w)->("-");
    goto OUT if $w eq "c";
  }
  $r .= "never";
  OUT: return $r . $cb->(1);
}
print g(), "\n";
