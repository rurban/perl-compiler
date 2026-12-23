use builtin qw(is_bool); no warnings "experimental::builtin";
our $sb; BEGIN { $sb = (1 == 1) }
my $one = 1;
my $empty = "";
print is_bool($one == 1) ? "t" : "f";
print is_bool($one == 2) ? "t" : "f";
print is_bool($one) ? "t" : "f";
print is_bool($empty) ? "t" : "f";
print is_bool($sb) ? "t" : "f";
print "ok";
