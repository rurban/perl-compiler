package Real; sub hi { "hi" }
package main;
BEGIN { *Alias:: = \%Real::; }
no strict "refs";
print "not " unless Alias->can("hi") and exists ${"Alias::"}{hi};
print Alias->hi;
