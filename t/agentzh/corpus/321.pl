BEGIN { require POSIX; my $o = \&POSIX::floor; no warnings; *POSIX::floor = sub { 1 + $o->(@_) }; *POSIX::SigSet::ismember = sub { "im" } }
package POSIX; no warnings; sub ceil { "pc" } package main;
print POSIX::floor(1.5), " ", POSIX::ceil(1.5), " ", POSIX::SigSet->new->ismember(1), " ", POSIX::fmod(7, 4), "\n";
