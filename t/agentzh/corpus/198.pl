package SBase;
sub greet { my $s = shift; "base".$s->{tag} }
package SKid;
our @ISA = ('SBase');
sub greet { my $s = shift; "kid" . $s->SUPER::greet() }
package main;
BEGIN { $_ = 'flow' }
no strict 'refs';
*{"main::indirect_greet"} = \&{"SKid::greet"};
my $o = bless { tag => 'T' }, 'SKid';
print main::indirect_greet($o), "-$_"
