sub rdef { my $x = shift; return "b" . $x }
sub gdef { "b" . $_[0] }
eval q(sub rdef { q(r) . $_[0] });
eval q(*gdef = sub { q(g) . $_[0] });
print rdef(9), gdef(9);
