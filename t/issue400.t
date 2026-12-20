#! /usr/bin/env perl
# https://github.com/rurban/perl-compiler/issues/400
# Class::XSAccessor creates its XSUBs at compile-time
use strict;
BEGIN {
  unshift @INC, 't';
  require TestBC;
}
use Test::More;
if (eval { require Class::XSAccessor; 1 }) {
  plan tests => 2;
} else {
  plan skip_all => "no Class::XSAccessor";
  exit;
}

ctestok(1, 'C,-O3', 'ccode400i', <<'EOF', 'C #400 use Class::XSAccessor');
use Class::XSAccessor constructor => "new", accessors => [ "foo" ];
my $o = main::->new( foo => "ok" );
print $o->foo, "\n";
EOF

ctest(2, '^1,2,1,3,1,0,1,0,5,Foo,7$', 'C,-O3', 'ccode400i', <<'EOF', 'C #400 all hash accessor types');
package Foo;
use Class::XSAccessor
  constructor => "new",
  accessors => { foo => "foo", bar => "b_key" },
  getters => { get_foo => "foo" },
  setters => { set_foo => "foo" },
  lvalue_accessors => { lv => "lv" },
  predicates => { has_foo => "foo" },
  exists_predicates => { ex_baz => "baz" },
  true => [ "yes" ], false => [ "no" ];
use Class::XSAccessor chained => 1, setters => { cset => "foo" };
package main;
my $o = Foo->new(foo => 1, b_key => 2);
$o->lv = 5;
my @r = ($o->foo, $o->bar, $o->get_foo);
$o->set_foo(3);
push @r, $o->foo, $o->has_foo ? 1 : 0, $o->ex_baz ? 1 : 0, $o->yes ? 1 : 0, $o->no ? 1 : 0, $o->lv;
push @r, ref($o->cset(7)), $o->foo;
print join(",", @r), "\n";
EOF
