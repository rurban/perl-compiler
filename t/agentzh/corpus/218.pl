BEGIN { *IO::Handle::myabs = \&CORE::abs }
print eval 'IO::Handle::myabs(-7)', " ", IO::Handle::myabs(-3), " done";
