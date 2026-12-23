sub cs_thump;
sub cs_proto($);
print "a$main::{cs_thump}";
print "b", ($main::{cs_proto} eq chr(36)) ? 1 : 0;
local $SIG{__WARN__} = sub {};
print "c", (eval 'sub cs_thump {}; 1') ? 1 : 0;
no strict "refs";
print "d", (defined &{"main::cs_thump"}) ? 1 : 0;
