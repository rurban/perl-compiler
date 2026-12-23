use Tie::Array;
tie my @a, 'Tie::StdArray';
@a = (1,2,3);
push @a, scalar(@a);
print "@a";
