#! /usr/bin/env perl
# GH #229 lexical variable names longer than 64 chars
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 1;
use B::C ();

ctestok(1,'C','ccode229g',<<'EOF1','#229 overlong lexical name');
my $a_very_long_lexical_variable_name_that_exceeds_sixty_characters_for_sure_xxxxxxxxxx = "ok\n";
print $a_very_long_lexical_variable_name_that_exceeds_sixty_characters_for_sure_xxxxxxxxxx;
EOF1
