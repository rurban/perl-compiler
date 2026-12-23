use charnames ":full", ":alias" => { EVIL => 0x263B };
my $qr = qr/(?i:\N{KELVIN SIGN})/;
print "k", ("k" =~ $qr ? 1 : 0);
print "a", ("\x{263B}" =~ m'^\N{EVIL}$' ? 1 : 0);
{ package CnT; sub tr2 { $_[0] eq "MYCHAR" ? "\x{263A}" : $_[0] } }
BEGIN { $^H{charnames} = \&CnT::tr2 }
print "c", ("\x{263A}" =~ m'^\N{MYCHAR}$' ? 1 : 0);
