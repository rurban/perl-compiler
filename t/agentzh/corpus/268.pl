use List::Util ();
package Ob; sub new { bless { c => $_[1] }, $_[0] }
package main;
our ($p, $n, $i, $m, $o);
BEGIN { $p = "s"; $p = \&List::Util::sum;
        $n = 1.5; $n = "$n"; $n = \&List::Util::sum;
        $i = 7; $i = "$i"; $i = \&List::Util::max;
        $m = "x"; $m =~ /x/g; $m = \&List::Util::min;
        $o = Ob->new(2.5); my $s = "$o->{c}"; $o->{c} = \&List::Util::sum; }
print join(",", $p->(1, 1), $n->(1, 2, 3), $i->(4, 9, 2), $m->(4, 9, 2), $o->{c}->(5, 5)), "\n";
