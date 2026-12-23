use re "eval";
my $s = "a{";
print(($s =~ q(^a(??{"{"})$)) ? "ok1" : "no1");
print(("b" =~ /^b(?{ 1 })$/) ? " ok2\n" : " no2\n");
