BEGIN { require List::Util; require POSIX; no strict "refs"; no warnings; for my $n (grep { defined &{"Scalar::Util::$_"} } sort keys %Scalar::Util::) { *{"Scalar::Util::$n"} = sub { "my$n" } } *Sub::Util::subname = sub { "mysubname" } }
print Scalar::Util::looks_like_number(), " ", Scalar::Util::readonly(), " ", Sub::Util::subname(), " ", defined(&Sub::Util::set_subname) ? 1 : 0, "\n";
