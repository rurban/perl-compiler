#! /usr/bin/env perl
# https://github.com/rurban/perl-compiler/issues/419
# perl_clone, with a new thread or fork on windows, recursed endlessly in
# padname_dup with the static padnames of outer lexicals.
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 4;
use Config;

my $fork = <<'EOF';
my $x = 1;
sub f { $x + 1 }
my $pid = fork;
die "fork: $!" unless defined $pid;
exit 0 unless $pid;
waitpid $pid, 0;
print $? == 0 && f() == 2 ? "ok\n" : "not ok\n";
EOF

my $thr = <<'EOF';
use threads;
sub f { my $x = shift; my $c = sub { $x + 1 }; $c->() }
my $r = threads->create(sub { f(1) })->join;
print $r == 2 ? "ok\n" : "not ok $r\n";
EOF

# the refs weakened at compile-time were saved as strong refs
my $weak = <<'EOF';
use Scalar::Util 'weaken';
our ($a, $wa, $h, $wh, $o, $wo);
BEGIN {
  $a = [1];     $wa = $a; weaken($wa);
  $h = {a => 1}; $wh = $h; weaken($wh);
  $o = bless {}, 'Foo'; $wo = $o; weaken($wo);
}
my $r = $wa->[0];
undef $a; $r++ unless defined $wa;
undef $wh; $r += $h->{a};
undef $o; $r++ unless defined $wo;
print $r == 4 ? "ok\n" : "not ok $r\n";
EOF

ctestok(1, 'C', 'ccode419i', $fork, 'C #419 fork with outer lexicals');
ctestok(4, 'C', 'ccode419i', $weak, 'C #419 compile-time weak refs');
SKIP: {
  skip "no threads", 2 unless $Config{useithreads};
  # threads sets the destruct level 2, which frees our static data
  ctestok(2, 'C,-fno-destruct', 'ccode419i', $thr, 'C #419 thread with outer lexicals');
  ctestok(3, 'C,-O3', 'ccode419i', $thr, 'C -O3 #419 thread with outer lexicals');
}
