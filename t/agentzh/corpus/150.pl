no warnings;
my $g1 = sub { sub () { 0; 8 } };
my $g2 = sub { sub ():method { 3 } };
my $w = "";
local $SIG{__WARN__} = sub { $w .= $_[0] };
{ use warnings "ambiguous";
  local *main::time = $g2->();
  my $t = eval q(()=time; 1);
  print "m", ($w eq "" && $t) ? 1 : 0;
}
print "a", $g1->()->(), "b", $g2->()->();
print "-ok" if !defined &main::__ANON__;
