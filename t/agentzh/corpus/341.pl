use feature "say";
sub rq_f { require Carp; 1 }
print join(",", map { exists $INC{$_} ? 1 : 0 } qw(Carp.pm Exporter.pm overloading.pm)), ";";
my $c = "Carp::croak"; print rq_f(), exists $INC{"Carp.pm"} ? 1 : 0, defined &$c ? 1 : 0, "\n";
