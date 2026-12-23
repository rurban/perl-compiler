our $p;
BEGIN { my $t = "\x{263A}\x{263A}xyz"; $t =~ /xy/g;
        $p = \pos($t); my $g = "$$p"; }
print "p=$$p\n";
