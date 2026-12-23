package Real8; sub hi { "H" }
package main;
use Scalar::Util qw(weaken isweak);
use constant roref => \7;
our ($fh, $strong, $weak);
BEGIN { *Ali8:: = \%Real8::; my $s = "m1\nm2\n"; open $fh, '<', \$s or die; $strong = { k => 5 }; $weak = $strong; weaken($weak); }
my $pat = "zz";
print Ali8->hi;
print "zz" =~ /^(??{$pat})$/ ? "R" : "r";
eval { ${\ roref} = 1 }; print $@ =~ /read-only/ ? "C" : "c";
print isweak($weak) ? "W" : "w", $weak->{k};
my $l = <$fh>; $l =~ s/\n//; print "-", $l;
