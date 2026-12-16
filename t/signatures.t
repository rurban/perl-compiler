#! /usr/bin/env perl
# signatures: argcheck, argelem, argdefelem (5.26 - 5.42), multiparam and
# paramtest (5.44)
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More;
if ($] < 5.026) {
  plan skip_all => "no signature ops with perl-$]";
  exit;
}
plan tests => 2;

my $script = <<'EOF';
use feature 'signatures'; no warnings;
sub a($x, $y=5, @r) { "$x $y @r" }
sub b($h, %o) { join ",", $h, map {"$_=$o{$_}"} sort keys %o }
sub c() { "c" }
sub d($, $z) { $z }
my $r = join "|", a(1), a(1,2,3,4), b(1, k=>2), c(), d(8,9);
eval { a() };
print "ok\n" if $r eq "1 5 |1 2 3 4|1,k=2|c|9" and $@ =~ /^Too few arguments/;
EOF

ctestok(1, 'C,-O3', 'ccode_sig', $script, 'C signatures');
ctestok(2, 'CC', 'ccode_sig', $script, 'CC signatures');
