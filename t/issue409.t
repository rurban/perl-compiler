#! /usr/bin/env perl
# GH #409 compile-time errors with lexical subs (op/lexsub.t)
use strict;
my @plan;
BEGIN {
  if ($ENV{PERL_CORE}) {
    unshift @INC, ('t', '../../lib');
  } else {
    unshift @INC, 't', "blib/arch", "blib/lib";
  }
  require TestBC;
  if ($] < 5.026) {
    @plan = (skip_all => "lexical subs need 5.26");
  } else {
    @plan = (tests => 1);
  }
}
use Test::More @plan;

ctestok(1,'C,-O3','ccode409i',<<'EOF','#409 lexical constant sub');
no warnings; my sub q () { "ok" } print q();
EOF
