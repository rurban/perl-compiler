#! /usr/bin/env perl
# https://github.com/rurban/perl-compiler/issues/309
# https://github.com/rurban/perl-compiler/issues/330
# subs from the main file in packages used by the compiler itself,
# e.g. Regexp (with Carp Regexp::CARP_TRACE) or IO::Handle were not saved.

use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 4;

my $cmt = '#309 Regexp::DESTROY';
my $script = 'sub Regexp::DESTROY() { print qq/ok\n/ } my $rx = qr//; undef($rx)';
ctestok(1, 'C,-O0', 'ccode309i', $script, 'C '.$cmt);
ctestok(2, 'C,-O3', 'ccode309i', $script, 'C -O3 '.$cmt);

$cmt = '#330 IO::Handle method on GLOB';
$script = '*STDOUT; sub IO::Handle::self { $_[0] }; (*STDOUT->self . "") =~ m/^GLOB/ and print "ok\n"';
ctestok(3, 'C,-O0', 'ccode330g', $script, 'C '.$cmt);
ctestok(4, 'C,-O3', 'ccode330g', $script, 'C -O3 '.$cmt);
