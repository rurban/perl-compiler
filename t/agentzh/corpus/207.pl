use Cwd ();
sub Cwd::getcwd :lvalue;
require attributes;
print join(",", sort(&attributes::get(\&Cwd::getcwd))), "\n";
