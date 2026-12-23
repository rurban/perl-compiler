our ($m, $o, $i, $n, $u, $s, $r, %h);
BEGIN { %h = (Moose_Meta_Attribute => 1, Blessed_key => 1, 42 => 1, 7 => 1, "\x{263a}k" => 1, Substr_key => 1);
  for (keys %h) {
    if ($_ eq "Moose_Meta_Attribute") { $m = $_; $m =~ /M/g }
    elsif ($_ eq "Blessed_key") { $o = $_; bless \$o, "Foo" }
    elsif ($_ eq "42") { $i = $_; my $x = $i + 0 }
    elsif ($_ eq "7") { $n = $_; my $x = $n * 1.5 }
    elsif ($_ eq "Substr_key") { $s = "abcdef"; $r = \substr($s, 0, 2); $$r = $_ }
    else { $u = $_; $u =~ /k/g } } }
my %t = (Moose_Meta_Attribute => "m", Blessed_key => "o", 42 => "i", 7 => "n", "\x{263a}k" => "u", Substr_key => "r");
print join(",", map { exists $t{$_} ? $t{$_} : "MISSING" } $m, $o, $i, $n, $u, $$r), "\n";
my $k = "42" x 20; $m = "x" . $k; $i = "y" . $k; $u .= "z";
print length($m), ",", length($i), ",", length($u), "\n";
