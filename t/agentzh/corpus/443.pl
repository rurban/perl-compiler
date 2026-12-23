BEGIN { $0 = "renamed" } BEGIN { *main::alias = \&main::f } sub f { "f" } print alias(), "\n";
