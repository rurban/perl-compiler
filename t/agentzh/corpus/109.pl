use feature 'class'; no warnings 'experimental::class';
our @ord;
class P { ADJUST { push @main::ord, q(P) } }
class K :isa(P) { ADJUST { push @main::ord, q(K1) } ADJUST { push @main::ord, q(K2) } }
K->new; print @main::ord;
