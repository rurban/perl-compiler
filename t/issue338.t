#! /usr/bin/env perl
# http://code.google.com/p/perl-compiler/issues/detail?id=338
# set qr UTF8 flags, t/testc.sh -q -O3 -A -c 20 39 44 71 131 143 1431 1432 330 333 338

use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 3;
use Config;

my $todo = ($] > 5.009 and $] < 5.011) ? "TODO " : "";
ctestok(1, 'C,-O3', 'ccode338i', <<'EOF', $todo.'C #338 qr utf8');
use utf8; my $l = "ñ"; my $re = qr/ñ/; print $l =~ $re ? qq{ok\n} : length($l)."\n".ord($l)."\n";
EOF

# $todo = ($] > 5.021) ? "TODO " : $todo; # 5.22 fixed with B-C-1.52_13
if ($[ < 5.025 or $Config{usecperl}) {
ctestok(2, 'C,-O3', 'ccode333i', <<'EOF', $todo.'C #333 qr utf8');
use encoding "utf8";
my @hiragana =  map {chr} ord("ぁ")..ord("ん");
my @katakana =  map {chr} ord("ァ")..ord("ン");
my $hiragana = join(q{} => @hiragana);
my $katakana = join(q{} => @katakana);
my %h2k; @h2k{@hiragana} = @katakana; 
$str = $hiragana;
$str =~ s/([ぁ-ん])/$h2k{$1}/go;
print $str eq $katakana ? "ok\n" : "not ok\n$hiragana\n$katakana\n";
EOF
} else {
  ok(1, "SKIP encoding pragma removed in v5.26 (hint: use cperl)");
}

# GH #338 Moose: a PV* body with an RV to &PL_sv_undef (\undef) is no
# static initializer with MULTIPLICITY
ctest(3, '^SCALAR,SCALAR,SCALAR,SCALAR$', 'C,-O3', 'ccode338i', <<'EOF', 'C GH #338 \undef');
our ($a2, $a3, $a4, $a5);
BEGIN { $a2 = "a"; $a2 = \undef; $a3 = "1"; $a3+0; $a3 = \undef;
  $a4 = "1.5"; $a4+0; $a4 = \undef; $a5 = "a"; $a5 =~ /./g; $a5 = \undef; }
print join(",", map { defined $$_ ? "def" : ref $_ } $a2, $a3, $a4, $a5), "\n";
EOF
