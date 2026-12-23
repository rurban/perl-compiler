no warnings "experimental::builtin";
use builtin "weaken";
sub Potshriggley {
format Potshriggley =
.
}
weaken(my $x = *Potshriggley{FORMAT});
undef *Potshriggley;
print defined($x) ? "leak" : "ok";
