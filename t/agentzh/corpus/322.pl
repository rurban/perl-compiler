BEGIN { $main::{Q} = *STDOUT; $main::{R} = *DATA } sub rd { my $fh = $main::{R}; scalar <$fh> }
print exists $main::{Q} ? "e " : "ne ", ref(\$main::{Q}), "\n"; print { $main::{Q} } "via Q\n";
my $a = rd(); print defined $a ? $a : "undef\n"; print scalar <DATA>;
__DATA__
one
two
