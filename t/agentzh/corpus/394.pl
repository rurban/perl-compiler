use Carp (); BEGIN { *utf8::zz = \&Carp::croak; *utf8::yy = \&IO::Handle::flush } print defined &utf8::zz ? 1 : 0, defined &utf8::yy ? 1 : 0, "\n";
