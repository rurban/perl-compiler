format STDOUT_TOP =
TOP
.
format OTHER =
other
.
format STDOUT =
body
.
print $~, ":", $^, ":", $=, "\n"; $~ = "OTHER"; write; print $~, ":", $-, ":", $%, "\n";
