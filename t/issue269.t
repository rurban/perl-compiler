#! /usr/bin/env perl
# GH #269 modification of a read-only constant ref did not die
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More tests => 2;
use B::C ();

my $script = <<'EOF1';
use constant roref => \2; eval { for (roref) { $_ = 42 } };
print "ok\n" if $@ =~ /^Modification of a read-only value attempted/;
EOF1
ctestok(1,'C','ccode269i',$script,'#269 readonly constant ref');
ctestok(2,'C,-O3','ccode269i',$script,'#269 readonly constant ref -O3');
