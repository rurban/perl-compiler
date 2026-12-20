#! /usr/bin/env perl
# https://github.com/rurban/perl-compiler/issues/436
# END blocks accessing compile-time objects failed with
# "Attempt to access disallowed key in a restricted hash", e.g. Test2/Test::More
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 2;

my $script = <<'EOF';
package Foo; sub new { bless {a=>1}, shift }
package main;
our $o; BEGIN { $o = Foo->new }
END { my $x = $o->{b}; $o->{c} = 1; print "ok\n" }
EOF

ctestok(1, 'C', 'ccode436i', $script, 'C #436 END with static object');
ctestok(2, 'C,-O3', 'ccode436i', $script, 'C -O3 #436 END with static object');
