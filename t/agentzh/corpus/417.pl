sub cc ($); sub cc ($) { "orig" } sub run { my ($w) = cc "x"; $w }
my $old = \&cc;
eval q{ *main::cc = sub ($) { "new" }; 1 } or die $@;
print run(), ",", $old->("x"), "\n";
