use IO::Handle (); print defined &IO::Handle::flush ? 1 : 0, IO::Handle::flush(*STDOUT) ? 1 : 0; my $c = \&IO::Handle::flush; print $c->(*STDOUT) ? 1 : 0, "\n";
