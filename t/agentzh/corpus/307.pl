our $s; BEGIN { $s = "x" x 40; substr($s, 0, 20, "") }
$s .= "z"; print length($s), " ", substr($s, -2), "\n";
