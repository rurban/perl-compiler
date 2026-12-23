use Scalar::Util ();
my ($obj, $weak);
BEGIN { $obj = {}; $weak = $obj; Scalar::Util::weaken($weak); }
print defined $weak ? 1 : 0;
undef $obj;
print defined $weak ? 1 : 0;
print "\n";
