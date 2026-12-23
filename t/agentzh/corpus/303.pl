BEGIN { package SPW; our $s = "1_0"; our @a = ("2_0", "x"); our %h = (k => "3_0") }
$SPW::s =~ s/_//; $SPW::a[0] =~ s/_//; $SPW::h{k} =~ tr/_//d;
print "$SPW::s $SPW::a[0] $SPW::h{k}\n";
