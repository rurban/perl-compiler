BEGIN { *myabs = \&CORE::abs; *mylc = \&CORE::lc }
print eval 'myabs(-7)', " ", eval 'mylc("ABC")', " ", myabs(-3), " done";
