#! /usr/bin/env perl
# GH #300 GvFORM of STDERR not saved
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 1;
use B::C ();

ctest(1,'^IO::File \|\| FORMAT$','C','ccode300i',<<'EOF1','#300 STDERR format');
format STDERR =
.
my $stdout = *STDOUT{IO};
my $stderr = *STDERR{FORMAT};
print ref($stdout).' || '.ref($stderr)."\n";
EOF1
