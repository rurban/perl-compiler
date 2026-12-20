#! /usr/bin/env perl
# https://github.com/rurban/perl-compiler/issues/427
# threaded: the package of a Class->method call in a sub was looked up
# in the main pad, so Net::DNS::DomainName1035 was not saved.
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More;
if (eval { require Net::DNS::Question; 1 }) {
  plan tests => 1;
} else {
  plan skip_all => "no Net::DNS";
  exit;
}

ctest(1, '^google.com$', 'C,-O3', 'ccode427i', <<'EOF', 'C #427 Net::DNS::DomainName1035->new');
use Net::DNS::Question;
my $q = Net::DNS::Question->new("google.com", "A");
print $q->qname, "\n";
EOF
