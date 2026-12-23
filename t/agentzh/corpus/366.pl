format STDOUT =
body
.
format OTHER =
other
.
BEGIN { $~ = "OTHER"; $= = 7 }
write;
print $~, ":", $=, "\n";
