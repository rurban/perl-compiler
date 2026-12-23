use List::Util (); BEGIN { eval qq{#line 1 "CcodeMod.pm"\n*utf8::zz = \\&List::Util::max; 1} or die $@ } print defined &utf8::zz ? 1 : 0, "\n";
