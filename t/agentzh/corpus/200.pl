my $f = "X\n\x{100}" . ("\x80" x 8);
my $e = $f;
utf8::encode($e);
{ use bytes; formline($f); }
print length($^A) == length($e) ? "blen-ok" : "blen-bad", "\n";
