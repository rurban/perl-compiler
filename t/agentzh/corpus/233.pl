my @flag = (0, 0, 0); sub X::DESTROY { $flag[$_[0]{i}] = 1 }
{ my $a; BEGIN { $a = \1 }     $a = bless {i=>0}, "X"; }
{ my $b; BEGIN { $b = \"str" } $b = bless {i=>1}, "X"; }
{ my $c; BEGIN { $c = \3.5 }   $c = bless {i=>2}, "X"; }
print "@flag";
