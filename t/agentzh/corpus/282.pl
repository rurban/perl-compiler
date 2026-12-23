our $r; BEGIN { $r = \*UNIVERSAL::can }
my @x = (UNIVERSAL::can("main", "nope"), \&UNIVERSAL::can, \&UNIVERSAL::can);
undef $r;
print defined &UNIVERSAL::can ? "can" : "-", " ", ref(\*UNIVERSAL::can), "\n";
