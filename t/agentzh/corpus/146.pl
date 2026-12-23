use utf8;
my $s = "ぁあぃ";
$s =~ tr/ぁ-ん/ァ-ン/;
my $n = "abc";
$n =~ tr/a-c/A-C/;
print (($s eq "ァアィ" and $n eq "ABC") ? "ok" : "bad-$s-$n");
