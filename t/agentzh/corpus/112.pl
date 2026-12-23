#!perl -w
BEGIN { $SIG{__WARN__} = sub { die qq(Dying on warning: ), @_ } }
sub f { "abc" =~ /(?<foo>.)./; return %+ }
f();
print q(ok);
