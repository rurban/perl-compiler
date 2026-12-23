use charnames ":full";
my $c = charnames::string_vianame("WHITE SMILING FACE");
printf "v%04X", charnames::vianame("GREEK SMALL LETTER ALPHA");
printf "s%04X", ord $c;
my $n = charnames::viacode(0x263A);
print "n", ($n eq "WHITE SMILING FACE" ? 1 : 0);
my $pat = "\\N{WHITE SMILING FACE}";
print "m", ("\x{263A}" =~ /$pat/ ? 1 : 0);
