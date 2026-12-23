use Scalar::Util ();
my ($obj, $w);
BEGIN { $obj = {}; $w = $obj; Scalar::Util::weaken($w); }
sub h { goto &utf8::is_utf8; print "BAD\n"; }
local $SIG{__WARN__} = \&h;
warn "x"; print "w1:", (defined $w ? 1 : 0), "\n";
undef $obj; warn "y"; print "w2:", (defined $w ? 1 : 0), "\n";
