my @flag = (0, 0); sub X::DESTROY { $flag[$_[0]{i}] = 1 }
{ my $x; BEGIN { $x = 1 } $x = bless {i=>0}, 'X'; }
{ my $y; BEGIN { $y = \&newsub } sub newsub {}; $y = bless {i=>1}, 'X'; }
print "flags=@flag";
