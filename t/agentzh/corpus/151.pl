sub rt_129916 { 42 }
print "r", (ref($main::{rt_129916}) eq "CODE") ? 1 : 0, "-", rt_129916();
