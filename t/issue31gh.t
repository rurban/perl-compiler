#! /usr/bin/env perl
# GH #31 compile-time PerlIO layers of STDIN/STDOUT/STDERR, use open qw(:std :utf8)
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 1;
use B::C ();

ctestok(1,'C','ccode31g',<<'EOF1','#31 use open :std layers');
use open qw(:std :utf8);
my %l = map { $_ => 1 } PerlIO::get_layers(STDERR);
print $l{utf8} ? "ok\n" : "not ok @{[keys %l]}\n";
EOF1
