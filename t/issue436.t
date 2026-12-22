#! /usr/bin/env perl
# https://github.com/rurban/perl-compiler/issues/436
# END blocks accessing compile-time objects failed with
# "Attempt to access disallowed key in a restricted hash", e.g. Test2/Test::More
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 4;
use Config;

my $script = <<'EOF';
package Foo; sub new { bless {a=>1}, shift }
package main;
our $o; BEGIN { $o = Foo->new }
END { my $x = $o->{b}; $o->{c} = 1; print "ok\n" }
EOF

ctestok(1, 'C', 'ccode436i', $script, 'C #436 END with static object');
ctestok(2, 'C,-O3', 'ccode436i', $script, 'C -O3 #436 END with static object');

# The dups of STDOUT and STDERR from BEGIN blocks, as the handles of Test2,
# all in globs with the same name, and the exit status of END blocks.
# Not with -qq as ctestok, there STDOUT is no file at compile-time.
my $name = 'ccode436i_3';
my $exe = $^O eq 'MSWin32' ? "$name.exe" : "./$name";
open my $fh, '>', "$name.pl" or die "$name.pl: $!";
print $fh <<'EOF';
sub clone { my $fd = shift; open(my $out, ">&$fd") or die "dup: $!";
            my $old = select $out; $| = 1; select $old; $out }
my ($o, $e, $o2);
BEGIN { $o = clone(1); $e = clone(2); $o2 = clone(1); }
print $e "# stderr\n";
print $o "ok 1\n";
print $o2 "ok 2\n";
END { $? = 3 }
EOF
close $fh;
my $runperl = $^X =~ m/\s/ ? qq{"$^X"} : $^X;
system "$runperl -Iblib/arch -Iblib/lib blib/script/perlcc -o $name $name.pl";
SKIP: {
  skip "no inodes on MSWin32", 2 if $^O eq 'MSWin32';
  my $result = `$exe`;
  my $status = $? >> 8;
  is($result, "ok 1\nok 2\n", 'C #436 dups of STDOUT and STDERR in BEGIN');
  is($status, 3, 'C #436 exit status set in END');
}
unlink $name, "$name.exe", "$name.pl", "$name.c";
