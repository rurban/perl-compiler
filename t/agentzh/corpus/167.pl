use utf8;
sub ustr { "ok" . substr(ref($_[0]), 0, 0) }
package Bäse { use overload q("") => \&main::ustr, fallback => 1 }
package Kïd { BEGIN { our @ISA = (q(Bäse)) } }
my $b = bless [], "Bäse";
my $k = bless [], "Kïd";
print "$b-$k";
