print scalar(<DATA>), exists $INC{"PerlIO.pm"} ? 1 : 0, exists $INC{"PerlIO/scalar.pm"} ? 1 : 0, "\n";
__DATA__
d
