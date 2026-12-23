package aa;
use re "eval";
our $c = 0;
"x" =~ /x(?{ $c++ })/;
print "aa=$aa::c main=$main::c";
