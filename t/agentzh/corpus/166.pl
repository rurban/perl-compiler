package Base2 { use overload q("") => "sstr2", fallback => 1; sub sstr2 { "N" . ref($_[0]) } }
package Kid2 { BEGIN { our @ISA = (q(Base2)) } }
my $k = bless [], Kid2::;
print "$k";
