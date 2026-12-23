my $r = "";
{ my ($v, $p);
BEGIN { my $s = "\x01\x02"; $v = \vec($s, 1, 8); my $f = "$$v";
my $t = "hello"; $t =~ /ll/g; $p = \pos($t); my $g = "$$p"; }
$r = "v=" . $$v . " p=" . $$p; }
print "$r\n";
