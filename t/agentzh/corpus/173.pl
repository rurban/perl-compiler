my $x = "vv";
our $code;
format STDOUT =
@<<<<<
do { $code = sub { $x }; $code->() }
.
write STDOUT;
print $code->(), "-end";
