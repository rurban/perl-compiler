sub IO::Handle::turn { "spun" }
print IO::Handle->turn, " ", IO::Handle->can("autoflush") ? 1 : 0, exists $INC{"IO/Handle.pm"} ? 1 : 0, UNIVERSAL::can(*STDOUT, "turn") ? 1 : 0, "\n";
