our $n; sub probe { $n++ } BEGIN { probe(); undef &probe; } print defined &probe ? 1 : 0, " $n\n";
