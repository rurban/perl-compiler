sub sstr { "S" . ref($_[0]) }
package Base { use overload q("") => \&main::sstr, fallback => 1 }
package Kid { BEGIN { our @ISA = (q(Base)) } }
my $k = bless [], Kid::;
print "$k";
