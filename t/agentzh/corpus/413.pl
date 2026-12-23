use B (); my $c = \&B::OP::name; print defined &$c ? 1 : 0, "\n";
