#! /usr/bin/env perl
# https://github.com/rurban/perl-compiler/issues/434
# C: Use of uninitialized value $cvname with lexical subs
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More;
if ($] < 5.018) {
  plan skip_all => "lexical subs since 5.18";
  exit;
}
plan tests => 1;

my $name = "ccode434i";
unlink("$name.c", "$name.pl");
open F, ">", "$name.pl";
print F <<'EOF';
no warnings;
use feature 'lexical_subs';
my sub foo { "ok" }
print foo();
EOF
close F;
my $X = $^X =~ m/\s/ ? qq{"$^X"} : $^X;
my $Mblib = Mblib;
my ($result, $out, $stderr) = run_cmd("$X -w $Mblib -MO=C,-o$name.c $name.pl", 300);
$stderr .= $out if $out;
unlike($stderr, qr/uninitialized value \$cvname/, "no uninitialized \$cvname warning");
unlink("$name.c", "$name.pl");
