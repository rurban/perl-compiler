sub func ($) { print "got $_[0];" }
func "direct";
$_ = "x"; /x(?{func "in regexp"})/;
print "done";
