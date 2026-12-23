BEGIN { require POSIX; require List::Util; no warnings; no strict "refs"; for my $n (qw(new addset delset emptyset fillset ismember)) { *{"POSIX::SigSet::$n"} = sub { "my$n" } } *Scalar::Util::looks_like_number = sub { "lln" } }
print POSIX::SigSet::new(), " ", POSIX::SigSet::ismember(), " ", Scalar::Util::looks_like_number(), " ", Scalar::Util::dualvar(5, "d"), " ", POSIX::floor(2.5), "\n";
