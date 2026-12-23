use utf8;
sub 原 () { 1 }
print 0+grep({ $_ eq "\x{539f}" } keys %::), 0+grep({ $_ eq "\345\216\237" } keys %::);
