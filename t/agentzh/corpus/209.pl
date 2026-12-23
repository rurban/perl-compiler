sub cs_never { 42 }
print "a", (ref($main::{cs_never}) eq "CODE") ? 1 : 0;
print "b", (ref(\$main::{cs_never}) eq "REF") ? 1 : 0;
print "c", main->can("cs_never")->();
