#! /usr/bin/env perl
# GH #409 lexical subs (op/lexsub.t)
use strict;
my @plan;
BEGIN {
  if ($ENV{PERL_CORE}) {
    unshift @INC, ('t', '../../lib');
  } else {
    unshift @INC, 't', "blib/arch", "blib/lib";
  }
  require TestBC;
  if ($] < 5.026) {
    @plan = (skip_all => "lexical subs need 5.26");
  } else {
    @plan = (tests => 6);
  }
}
use Test::More @plan;

ctestok(1,'C,-O3','ccode409i',<<'EOF','#409 lexical constant sub');
no warnings; my sub q () { "ok" } print q();
EOF

# an unsaved pad entry shifted the following pad slots
ctestok(2,'C,-O3','ccode409i',<<'EOF','#409 our sub called with &');
{ our sub foo { 42 } print "ok" if &foo == 42 }
EOF

# PL_padname_undef and PL_padname_const names in cv_clone_pad
ctestok(3,'C,-O3','ccode409i',<<'EOF','#409 state subs closing over each other');
use feature "state"; no warnings;
my $s = sub { state sub s1; state sub s2 { \&s1 } sub s1 { \&s2 } print "ok" if s1() == \&s2 };
&$s;
EOF

# the CvOUTSIDE of the protosub was the unsaved eval CV
ctestok(4,'C,-O3','ccode409i',<<'EOF','#409 my sub defined in BEGIN { eval }');
no warnings; { my sub z; BEGIN { eval "sub z {4}" } print "ok" if z() == 4 }
EOF

# HvAMAGIC of the stash and CvNAME_HEK of the lexical sub
ctestok(5,'C,-O3','ccode409i',<<'EOF','#409 state sub as overload method');
use feature "state"; no warnings;
{ state sub quire {qr "quires"} package o { use overload qr => \&quire } print "ok" if "quires" =~ bless([], o::) }
EOF

ctestok(6,'C,-O3','ccode409i',<<'EOF','#409 my sub as overload method');
no warnings;
{ my sub quire {qr "quires"} package mo { use overload qr => \&quire } print "ok" if "quires" =~ bless([], mo::) }
EOF
