BEGIN { $ENV{BC_ENV304} = "set"; $ENV{BC_ENV304T} = 1; delete $ENV{BC_ENV304T} } print exists $ENV{BC_ENV304} ? $ENV{BC_ENV304} : "unset", " ", exists $ENV{BC_ENV304T} ? "kept" : "deleted", "\n";
