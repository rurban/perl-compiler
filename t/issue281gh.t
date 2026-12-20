#! /usr/bin/env perl
# GH #281 nested format: CvOUTSIDE of the inner format was not set
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 1;
use B::C ();

ctest(1,'^birds\nnest$','C,-O3','ccode281g',<<'EOF1','#281 nested format');
open(NEST, '>', 'ccode281g.tmp');
format NEST =
@<<<
{
    my $birds = "birds";
    local *NEST = *BIRDS{FORMAT};
    write NEST;
    format BIRDS =
@<<<<<
$birds;
.
    "nest"
}
.
write NEST;
close NEST;
open(NEST, '<', 'ccode281g.tmp'); print <NEST>; close NEST; unlink 'ccode281g.tmp';
EOF1
