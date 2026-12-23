sub removed2 { 24 }
sub bound2 { removed2() }
{ no strict; undef *{"removed2"} }
eval { bound2() };
print $@ =~ /Undefined subroutine/ ? "ok-unbound" : "NOT-unbound";
