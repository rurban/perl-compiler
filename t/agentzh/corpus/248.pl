our $obj; sub nn {1} BEGIN { $obj = \&nn; }
print "ok ", $obj->(), "\n";
