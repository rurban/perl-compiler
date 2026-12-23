{ package T; sub TIEHANDLE { bless [] } sub READLINE { "tied\n" } } BEGIN { tie *STDIN, "T" } print tied(*STDIN) ? "t=" . scalar(<STDIN>) : "untied\n";
