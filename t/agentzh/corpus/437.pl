{ package T; sub TIEHANDLE { bless *STDIN{IO}, shift } sub READLINE { "self\n" } } BEGIN { tie *STDIN, "T" } print tied(*STDIN) ? "t=" . scalar(<STDIN>) : "untied\n";
