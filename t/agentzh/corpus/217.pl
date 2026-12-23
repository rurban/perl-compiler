use Hash::Util::FieldHash qw(fieldhash);
BEGIN { fieldhash our %h; }
my $k = []; $h{$k} = "v"; print "fh=", $h{$k}, "\n";
