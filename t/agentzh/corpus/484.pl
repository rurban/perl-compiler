# A signal handler a BEGIN block set by name - IGNORE, or the name of a sub - reaches the binary, as under perl
BEGIN { $SIG{USR1} = "IGNORE"; $SIG{USR2} = "h" } sub h { print "h $_[0]\n" }
$| = 1; kill USR1 => $$; kill USR2 => $$; print "alive $SIG{USR1} $SIG{USR2}\n";
