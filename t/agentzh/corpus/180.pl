use re 'eval';
my $n = 1;
print "A1" =~ m{^A(??{ "0123" =~ /((??{$n}))/; $1 })$} ? "ok" : "nok";
