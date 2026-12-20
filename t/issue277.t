#! /usr/bin/env perl
# GH #277 segfault with an empty sub with attributes, and GH #304 empty lexsubs:
# no padlist saved, but CvPADLIST()->xpadl_outid was set
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 4;
use B::C ();

ctestok(1,'C','ccode277i',<<'EOF1','#277 empty sub with attributes');
sub t2 : lvalue; print qq/ok\n/;
EOF1

ctestok(2,'C,-O3','ccode277i',<<'EOF2','#277 attributes::get of empty sub');
require attributes; sub xyz::valid :lvalue;
print qq/ok\n/ if "@{[ &attributes::get(\&xyz::valid) ]}" eq "lvalue";
EOF2

SKIP: {
  skip "no lexical_subs", 2 if $] < 5.022;
  ctestok(3,'C','ccode277i',<<'EOF3','#304 empty lexsub');
no warnings; use feature "lexical_subs"; my sub a; print qq/ok\n/;
EOF3

  ctestok(4,'C','ccode277i',<<'EOF4','#304 empty lexsubs with refaliasing');
use feature qw/lexical_subs refaliasing state/; no warnings;
state sub as; my sub b; (\&b) = (\&ThatSub); print "ok\n";
EOF4
}
