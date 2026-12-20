#! /usr/bin/env perl
# https://github.com/rurban/perl-compiler/issues/74
# CC: segfault with sort if the comparison block or sub calls another sub.
# leavesub of the inner sub was skipped with PERLSI_SORT.
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 2;

ctest(1, '^a b c$', "CC", "cccode74i", <<'EOF', "CC sort sub calling sub #74");
sub f { my ($arg) = @_; $arg }
sub my_sort { f($a) cmp f($b) }
my @sorted = sort(my_sort qw(c b a));
print "@sorted";
EOF

ctest(2, '^10 3 2$', "CC", "cccode74i", <<'EOF', "CC sort block calling sub");
sub g { my $x = shift; $x * 2 }
my @m = sort { g($b) <=> g($a) } 3, 10, 2;
print "@m";
EOF
