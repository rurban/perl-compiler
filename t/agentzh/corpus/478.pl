# A BEGIN-time string eval that defines a sub leaves no _<(eval N) glob in %main::, where the main file keeps its own, as perl does
BEGIN { eval q{ sub f { 42 } 1 } or die $@ }
my $mb; BEGIN { $mb = exists $main::{"_<" . __FILE__} ? 1 : 0 }
my @k = sort grep { /^_<\(eval/ } keys %main::;
print "keys=", (@k ? join(",", @k) : "none"), " f=", f(), " m=", ((exists $main::{"_<" . __FILE__} ? 1 : 0) == $mb ? "kept" : "moved"), "\n";
