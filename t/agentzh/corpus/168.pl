BEGIN { $^H{bc_m7} = "v7" }
sub by { $b <=> $a }
sub h { my $hr = (caller(0))[10]; $hr->{bc_m7} }
sub sstr { "OM" . scalar @{$_[0]} }
package OM { use overload q("") => \&main::sstr, fallback => 1 }
package main;
my @s = sort by (2,9,4);
my $o = bless [1,2], OM::;
print "@s $o ", h();
