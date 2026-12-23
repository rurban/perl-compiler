package T;
sub TIEARRAY { my $c = shift; bless [10,20,30], $c }
sub FETCH { $_[0]->[$_[1]] }
sub FETCHSIZE { scalar @{$_[0]} }
package main;
our @a;
BEGIN { tie @a, 'T' }
print "ok" if $a[2] == 30;
