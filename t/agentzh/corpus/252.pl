package T; sub TIEHASH { bless {} } sub FETCH { "v-$_[1]" } sub STORE { }
package main;
our $re; my $x; BEGIN { tie my %h, "T"; $x = \$h{k2}; my $f = "$$x"; $re = qr/2$/; }
my $r = ""; my $l = "L";
L: for my $i (0 .. 3) { if ("e$i" =~ $re) { $r .= "<" . $$x . ">"; last $l } $r .= $i; }
print "$r ", ref($x), "\n";
