our $x; BEGIN { $x = 1; *Foo::K = $x ? sub () { !!1 } : sub () { !!0 }; *Foo::Z = $x ? sub () { !!0 } : sub () { !!1 } }
sub Foo::N () { !!1 }
my @r = map { my $v = eval "Foo::$_()"; defined $v ? ($v ? "T" : "F") : "E" } qw(K Z N);
print @r, " ", defined &Foo::K ? 1 : 0, defined &Foo::Z ? 1 : 0, defined &Foo::N ? 1 : 0, "\n";
