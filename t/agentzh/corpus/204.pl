sub utf8::valid :lvalue :method;
require attributes;
print join(",", sort(&attributes::get(\&utf8::valid))), "\n";
