#! /usr/bin/env perl
# B::CC -ftype-infer: the flow analysis of the lexical types must not change
# the behaviour, also with captured, aliased, tied and redone lexicals.
use strict;
BEGIN {
  if ($ENV{PERL_CORE}) {
    @INC = ('t', '../../lib');
  } else {
    unshift @INC, 't';
  }
  require TestBC;
}
use Test::More;
if ($] < 5.010) {
  plan skip_all => "-ftype-infer tests need state";
}
plan tests => 8;
my $base = "ccode_infer";

my $loops = <<'EOF';
use strict;
my $g = 0;
my $cap = 10;
my $inc = sub { $cap = $cap + 1; $cap };
our @log;
sub note { push @log, join(",", @_); scalar @log }
sub fib { my $n = shift; return $n if $n < 2; my $a = 0; my $b = 1; my $i = 2;
  while ($i <= $n) { my $t = $a + $b; $a = $b; $b = $t; $i++; } $b }
sub rfib { my $n = shift; my $r = 0; $r = $n < 2 ? $n : rfib($n - 1) + rfib($n - 2); $r }
sub calls { my $s = 0; for (my $i = 0; $i < 4; $i++) { note($i); $s += $i; note("s", $s) if $i % 2; } $s }
sub nestloop { my $c = 0; my $i = 0;
  while ($i < 5) { my $j = 0; $i++; next if $i == 2;
    while (1) { $j++; last if $j > $i; $c += $j * 0.5; } }
  "$c $i" }
sub tern { my $c = shift; my $x = 0; $x = $c ? 1 : 2.5; my $y = 0; $y = $x; $y = $y - 1; my $z = 3; $z = -$y; "$x $y $z" }
sub chain { my $p = 0; my $q = 0; $p = $q = 7; $q = $q * 2; my $r = 1; ($r = 5) =~ s/5/six/; "$p $q $r" }
sub post { my $i = 3; my $o = 0; $o = $i++; my $d = 9; $d--; --$d; my @a = (10, 20, 30, 40, 50); my $k = 0; my $e = $a[$k++] + $a[$k]; "$i $o $d $k $e" }
sub late { note("before"); my $w = 0; if (@log) { $w = $w + 2 } else { $w = $w + 3 } my $v = 1; $v = $v * $w; note("mid", $v); $v = $v + 0.5; "$w $v" }
sub tryit { my $n = 0; my $m = 5; eval { $n = $n + 1; $m++; note("in eval"); die "x\n" if $n; $n = $n + 10; }; $n = $n + 100; $m = $m + $n; "$n $m" }
sub st { use feature 'state'; state $cnt = 0; $cnt = $cnt + 1; my $l = 0; $l = $l + $cnt; $l }
sub strinc { my $s = "az"; $s++; my $u; $u++; my $b = 1; $b = $b + 1; "$s $u $b" }
sub ints { my $i = 17; my $m = $i % 5; my $sh = 1; $sh = 1 << $m; my @a = (1..9); my $e = $a[$m]; my $f = sprintf("%d|%s", $i, $m); my $eq = $m == 2 ? "two" : "not"; "$m $sh $e $f $eq" }
sub untilloop { my $n = 10; my $steps = 0; until ($n <= 1) { $n = $n % 2 ? $n * 3 + 1 : $n / 2; $steps++; } do { $steps++ } while ($steps < 8); "$n $steps" }
sub copyback { my $a = 1.5; my $b = 0; $b = $a; $a = $a * 2; my $c = 0; $c = $b + $a; note($c); $c = $c + 1; $c }
sub modifier { my $x = 0; $x = $x + $_ for 1 .. 4; my $y = 1; $y = $y * 2 while $y < 50; "$x $y" }
sub byval { my $v = 4; $v = $v + 1; my $r = note($v); $v = $v + $r; $v }
$g = $g + 1 while $g < 3;
$inc->(); $inc->();
print "$g $cap ", fib(20), " ", rfib(10), " ", calls(), " ", nestloop(), "\n";
print tern(1), " ", tern(0), " ", chain(), " ", post(), " ", late(), "\n";
print tryit(), " ", st(), " ", st(), " ", strinc(), " ", ints(), "\n";
print untilloop(), " ", copyback(), " ", modifier(), " ", byval(), "\n";
print join(";", @log), "\n";
EOF
my $loops_out = <<'EOF';
3 12 6765 55 6 16 5
1 0 0 2.5 1.5 -1.5 7 14 six 4 3 7 1 30 2 2.5
101 107 1 2 ba 1 2 2 4 3 17|2 two
1 8 5.5 10 64 16
0;1;s,1;2;3;s,6;before;mid,2;in eval;4.5;5
EOF

my $captures = <<'EOF';
use strict; use warnings;
my $shared = 0;                              # captured by a named sub
sub bump { $shared = "s$shared" }
$shared = $shared + 1; bump();
my $clo = 0;                                 # captured by a closure
my $f = sub { $clo = "c$clo" };
$clo = $clo + 2; $f->();
my $fv = 0; $fv = $fv + 3;                   # captured by a format
format STDOUT =
fmt @<<<
$fv
.
my $endv = 0; $endv = $endv + 4;             # captured by an END block
END { print "end $endv\n" }
my $free = 0; $free = $free + 5;             # not captured
print "$shared $clo $free\n";
sub maps { my $n = 0; my @a = map { $n = $n + $_; $n } 1 .. 4; my $i = 0; my @b = grep { $i++ < 2 } 5 .. 9; my $j = 0; $j = $j + 1 for @b; "@a|@b|$n $i $j" }
sub rx { my $m = 0; $m = $m + 1 while "abcabc" =~ /b/g; my $s = 0; (my $str = "a1b22") =~ s/(\d+)/$s = $s + $1; "<$1>"/ge; "$m $s $str" }
sub labels { my $c = 0; my $o = 0; OUTER: while ($o < 5) { $o++; my $i = 0; while ($i < 5) { $i++; next OUTER if $i > $o; last OUTER if $o == 4; $c += $i; } } my $r = 0; my $once = 0; for my $x (1 .. 3) { $r = $r + $x; if ($x == 2 and !$once) { $once = 1; redo } } "$c $o $r" }
sub warnh { my $w = 0; local $SIG{__WARN__} = sub { $w = $w + 1 }; warn "a\n"; warn "b\n"; $w = $w * 2; $w }
sub listas { my ($a, $b) = (1, 2); $a = $a + $b; my $c = 0; ($c, $b) = ($b, $a); $c = $c + 0.5; "$a $b $c" }
sub wh { my @d = (3, 4, 5); my $count = 0; my $sum = 0; while (defined(my $e = shift @d)) { $count++; $sum += $e } my $avg = 0; $avg = $sum / $count; "$count $sum $avg" }
sub early { my $n = shift; my $acc = 1; return $acc if $n < 1; $acc = $acc * $n; my $z = 0; $z = $acc - 1; return "$acc $z" }
sub neg { my $z = 0; $z = $z - 1.5; my $a = abs($z); my $i = int($a * 3); my $q = 2 ** 3; my $h = 0; $h = hex("ff") + $i; "$z $a $i $q $h" . ($z < 0 ? " neg" : "") }
print maps(), " ", rx(), " ", labels(), " ", warnh(), "\n";
print listas(), " ", wh(), " ", early(0), " ", early(3), " ", neg(), "\n";
EOF
my $captures_out = <<'EOF';
s1 c2 5
1 3 6 10|5 6|10 5 2 2 23 a<1>b<22> 10 4 8 4
3 3 2.5 3 12 4 1 3 2 -1.5 1.5 4 8 259 neg
end 4
EOF

my $signatures = <<'EOF';
use v5.36; no warnings;
sub sig($x, $y = 2, @r) { my $n = 0; $n = $n + $x * $y; $x = $x + 1; $y++; my $c = 0; $c = $c + @r; "$n $x $y $c" }
sub lexsub { my $z = 0; my sub add1 { $z = $z + 1 } add1(); add1(); $z = $z * 2; $z }
sub ch { my $a = 1; my $b = 2; my $c = 3; my $r = 0; $r = $r + 1 if $a < $b <= $c; $r = $r + 10 if $a == $b != $c; $r }
sub dfl { my $u; my $d = 0; $d = ($u // 5) + 1; my $e = 0; $e ||= 7; $e = $e * 2; my $f = 1; $f //= 9; $f = $f + 1; "$d $e $f" }
say sig(3), " ", sig(3, 4, 5, 6), " ", lexsub(), " ", ch(), " ", dfl();
EOF
my $signatures_out = "6 4 3 0 12 4 5 2 4 1 6 14 2\n";
# my $x; is typed without its undef only if it is assigned before any read
my $decls = <<'EOF';
sub f { my ($dx, $dy); my $e; $dx = 1.5 * 2; $e = $dx + 1; $dy = $e; $dy }
sub g { my $r; $r = $r + 1 if @_; $r = 2.5; $r }
sub h { my $u; my $d = defined $u ? 1 : 0; $u = 1.5; $u + $d }
sub w { my $w; for (1 .. 2) { $w = 1.5 } $w }
sub z { my $z; { $z = 2.5 } $z }
sub loop { my $s = 0; for my $i (1 .. 3) { my ($t, $u); $t = $i * 0.5; $u = $t + $s; $s = $u } $s }
print f(), " ", g(1), " ", h(), " ", w(), " ", z(), " ", loop(), "\n";
EOF
my $decls_out = "4 2.5 1.5 1.5 2.5 3\n";
chomp( $loops_out, $captures_out, $signatures_out, $decls_out );    # as ctest does

ctest(1, '^'.quotemeta($loops_out).'$', "CC,-O1,-ftype-infer", $base, $loops,
      "typed loops, calls and copy-back");
ctest(2, '^'.quotemeta($captures_out).'$', "CC,-O1,-ftype-infer", $base, $captures,
      "captured and aliased lexicals stay untyped");
SKIP: {
  skip "signatures and chained comparisons need 5.36", 1 if $] < 5.036;
  ctest(3, '^'.quotemeta($signatures_out).'$', "CC,-O2,-ftype-infer", $base, $signatures,
        "signatures, lexical subs, chained comparisons");
}
ctest(4, '^'.quotemeta($decls_out).'$', "CC,-O2", $base, $decls,
      "declarations assigned before a read");

# Native arrays of numbers, and the arrays which may not be native: passed
# as sub argument, with $#len, with a variable index, captured by a closure
# which stores a string, and with a reference to an element.
my $natives = <<'EOF';
my (@n, @i, @arg, @len, @var, @clo, @ref);
BEGIN { @n = (0, 1.5, 2.5); @i = (1, 2, 3); @arg = (1.5, 2); @len = (1.5, 2); @var = (1.5, 2); @clo = (1.5, 2); @ref = (1.5, 2) }
sub inc { $_[0] = "str" }
sub num { my $x = 2.0; $n[1] = - $x / 4; $n[2] -= $x * $n[0]; $n[0] += 0.25; $n[1] + $n[2] + $n[0] }
sub int3 { $i[0] = $i[1] + $i[2]; $i[2] -= 1; $i[0] * $i[2] }
sub last_store { $n[2] = $n[1] * 2 }
inc($arg[0]);
my $k = 1; my $l = $#len;
my $c = sub { $clo[0] = "c" }; $c->();
my $r = \$ref[1]; $$r = "r";
print num(), " ", int3(), " ", last_store(), " $n[0] $n[1] $n[2] $i[0] $i[1] $i[2] ",
  "$arg[0] $l $var[$k] $clo[0] $ref[1]\n";
EOF
ctest(5, '^'.quotemeta("2.25 10 -1 0.25 -0.5 -1 5 2 2 str 1 2 c r").'$', "CC,-O2", $base,
      $natives, "native arrays");

# The types of the arguments and return values of the closed subs, which are
# only called by their name. Not with an argument modified by its alias, a
# list as argument, a reference to the sub, its name as string or method, or
# its glob.
my $ipo = <<'EOF';
use strict;
our ($g, $cb, @log);
sub idx { my $dt = $_[0]; my $x = 0; $x = $dt * 2; $x }
sub lst { my ($a, $b) = @_; my $s = 0; $s = $a + $b; $s }
sub opt { my ($a, $b) = @_; defined $b ? $a + $b : $a }
sub shf { my $n = shift; my $m = shift; $n - $m }
sub rec { my $n = shift; return $n if $n < 2; rec($n - 1) + rec($n - 2) }
sub half { $_[0] / 2 }
sub strnum { $_[0] ? 1.5 : "x" }
sub dbl { my $n = $_[0]; $n * 2 }
sub inc { $_[0]++ }
sub setstr { $_[0] = "s" }
sub viafor { $_ = "f$_" for @_; 1 }
sub viamap { my @r = map { $_ .= "m" } $_[0]; scalar @r }
sub rd { my $v = $_[0]; $v + 1 }
sub tail { half($_[0] * 4) }
sub early { my $n = $_[0]; return "neg" if $n < 0; for my $i (1 .. 2) { $n = $n + $i } $n }
sub cond { my $a = shift; my $b = shift if @_; defined $b ? "$a,$b" : "$a" }
sub refd { my $n = $_[0]; $n + 1 }
sub held { my $n = $_[0]; $n . "h" }
BEGIN { $cb = \&held }
sub byname { $a <=> $b }
sub meth { my $n = $_[1]; $n * 3 }
sub Other::meth { my $n = $_[1]; $n . "o" }
sub viaglob { *idx2{CODE}->("5") }
sub idx2 { my $n = $_[0]; $n + 1 }
sub count { my $n = @_; my $f = $_[0]; $f = $f + $n; $f }
sub lists { my @a = (1.5, 2); my $r = lst(@a); my $o = opt(@a[0, 0]); "$r $o" }
my $e = idx(0.01); $e = $e + 1;
my $s = lst(1.5, 2); $s = $s * 2;
my $o1 = opt(1); my $o2 = opt(1, 2.5); $o1 = $o1 + $o2;
my $d = shf(5, 1.5); $d = $d + 1;
my $f = rec(12); $f = $f + 0.5;
my $h = half(3); $h = $h + 1;
my $r = strnum(1); $r = $r . "z"; my $r0 = strnum(0); $r0 = $r0 . "z";
my $x = 1; inc($x); $x = $x + 1;
my $y = 2; setstr($y); $y = $y . "t";
my $z = 3; viafor($z); my $w = 4; viamap($w);
my $q = 2; $q = $q * 2; my $p = rd($q); $q = $q + $p;
my $t = tail(1.5); $t = $t + 1;
my $c = sub { dbl($_[0]) + 1 };
my $rf = \&refd;
{ no warnings; print dbl("3abc"), " "; }
print "$e $s $o1 $d $f $h $r $r0 $x $y $z $w $q $p $t ", early(-1), " ", early(1.5), " ",
  cond(1), " ", cond(1, 2), " ", $c->(2.5), " ", $rf->(1), " ", refd("7"), " ", $cb->(1), " ",
  held(2.5), " ", join(",", sort byname 3, 1, 2), " ", Other->meth(2), " ", meth(0, 1.5), " ",
  idx2(1), " ", viaglob(), " ", count(1.5, 2, 3), " ", lists(), "\n";
EOF
ctest(6, '^'.quotemeta("6 1.02 7 4.5 4.5 144.5 2.5 1.5z xz 3 st f3 4m 9 5 4 neg 4.5 1 1,2 6 2 8 1h 2.5h 1,2,3 2o 4.5 2 6 4.5 3.5 3").'$', "CC,-O2", $base,
      $ipo, "types of arguments and return values");

# The closed subs which only compute numbers are C functions, called
# directly: with native arrays, nested, with the line of an error. Not a
# call with any other argument.
my $direct = <<'EOF';
use strict;
my (@v, @c);
BEGIN { @v = (1.5, 2.5, 4); @c = (1, 2) }
sub hyp { my ($a, $b) = @_; my $s; $s = $a * $a + $b * $b; sqrt($s) }
sub scale { my $f = shift; $v[0] *= $f; $v[1] = $v[1] * $f; $v[2] -= $f / 2; $v[0] + $v[1] }
sub mean { my $n = $_[0] + $_[1]; my ($unused, $h); $h = $n / 2; return $h }
sub both { my $p = $_[0]; my $x = hyp($p, 4.0); my $y = mean($x, $p); $x - $y }
sub neg { my $d = $_[0] * 1.0; my $m = - $d; $m / 4 }
sub cnt { $c[0] = $c[0] + $_[0]; $c[1] += 1; $c[0] * $c[1] }
sub root { my $r = $_[0] - 10.5; my $q; $q = sqrt($r); $q + 0.0 }
sub ints { my $i = 3; my $j = $i + $_[0]; $j * 2 }
sub branch { my $x = $_[0] * 2.5; $x = $x + 1 if $x > 3; $x }
sub setarg { $_[0] = "s$_[0]" }
sub pass { setarg($_[0]); 1 }
my $al = 1; $al = $al + 1; pass($al); $al = $al . "!";
my $t = 3.0; $t = $t * 1.0;
scale(2.0);
my $h = hyp($t, 4.0); $h = $h + 0.5;
my @l = (mean(1.5, $t), mean($t - 1, $t * 2 + 1));
my $k = "7"; my $far = mean(abs($t), 2.5); my $str = mean($k + 0, 1.0);
print "$h @l $far $str ", both(3.0), " ", neg(2.0), " ", cnt(1.5), " ", cnt(2.5), " ",
  ints(1.5), " ", branch(0.5), " ", branch(2.0), " $v[0] $v[1] $v[2] $c[0] $c[1] ",
  eval { root(11.5) }, " ", (eval { root(1.5); 1 } ? "ok" : $@ =~ /^(Can.t take sqrt of -9) at .* line 10\.$/ ? $1 : $@), " $al\n";
EOF
ctest(7, '^'.quotemeta("5.5 2.25 4.5 2.75 4 1 -0.5 7.5 20 9 1.25 6 3 5 3 5 4 1 Can't take sqrt of -9 s2!").'$', "CC,-O2", $base,
      $direct, "direct C calls of closed subs");

# Direct subs with branches, loops and integers, with the errors of perl.
# Not with a do while, a label, a redo, a call of itself, a string, or a
# logical op whose value is assigned to later. $_ is an integer at the begin
# of the body of a loop or map over a range of numbers: not after a call
# or an assignment, with a redo, or with a range of strings.
my $control = <<'EOF';
use strict;
our $done;
sub w1 { my $n = $_[0]; my $s = 0.5; my $i = 0; while ($i < $n) { $s += $i * 0.5; $i++; } $s }
sub f1 { my $n = $_[0]; my $s = 0.5; for (my $i = 0; $i < $n; $i++) { next if $i == 3; last if $s > 100.0; $s += $i * 0.5; } $s }
sub e1 { my $n = $_[0]; my $s = 0.5; for my $i (1 .. $n) { $s += $i * 0.5 } $s }
sub c1 { my $x = $_[0]; my $y = $_[1]; if ($x < $y) { return $y - $x } elsif ($x == $y) { return 0.0 } else { $x -= $y } $x * 2 }
sub c2 { my $x = $_[0]; $x < 0.0 ? -$x : $x }
sub u1 { my $x = $_[0]; my $s = 1.5; until ($x <= 0) { $s *= 2; $x-- } unless ($s > 5) { $s = 5.5 } $s }
sub i1 { use integer; my $a = $_[0] * 7 + $_[1]; my $b = $a / 3 - $a % 5; -$b * 2 }
sub m1 { my $a = $_[0]; my $b = $_[1]; my $m = $a % $b; my $p = $a ** 2; $m + $p }
sub l1 { my $a = $_[0]; my $b = $_[1]; my $r = ($a > 0.0 && $b > 0.0) ? $a * $b : 0.0; my $t = $a || $b; $r + $t }
sub g1 { my $n = $_[0]; my $c = 0; my $i = 0; while (1) { $i++; next if $i % 2; last if $i > $n; $c += $i; } $c }
sub n1 { my $n = $_[0]; my $m = $_[1]; my $s = 0.0; for my $i (1 .. $n) { for my $j ($i .. $m) { next if $j == 2; $s += $i * $j * 0.5 } } $s }
sub d1 { my $a = $_[0]; my $b = $_[1]; my $q = $a / $b; $q }
sub p1 { my $x = $_[0]; my $y = $x; $y++; my $z = $y--; $z + $y * 0.5 }
sub ov { use integer; my $big = $_[0] * $_[0] * $_[0]; $big + $_[0] ** 3 }
sub cmp3 { my $a = $_[0]; my $b = $_[1]; ($a <=> $b) * 2 }
sub rng { my $a = $_[0]; my $b = $_[1]; my $s = 0; for my $i ($a .. $b) { $s += $i } $s }
sub dw { my $n = $_[0]; my $s = 0.5; do { $s += $n; $n-- } while ($n > 0); $s }
sub lb { my $n = $_[0]; my $s = 0.5; O: for my $i (1 .. $n) { for my $j (1 .. $n) { next O if $j > $i; $s += $j } } $s }
sub rd { my $n = $_[0]; my $s = 0.5; my $once = 0; for my $i (1 .. $n) { $s += $i; if ($i == 2 and !$once) { $once = 1; redo } } $s }
sub fact { my $n = $_[0]; $n < 2 ? 1 : $n * fact($n - 1) }
sub strs { my $n = $_[0]; my $s = $n . "0"; $s + 0.5 }
sub alias { my ($c, $x, $y) = @_; ($c ? $x : $y) + ($x = 3.5) }
sub nancmp { my ($a, $b) = @_; my $c = $a <=> $b; defined $c ? $c + 0.5 : -9.5 }
sub tri { use integer; my $s = $_[0] + $_[1]; ($s ** 2 + $s) / 2 }
sub twice { $_[0] * 2 }
sub half { $_[0] / 2 }
sub len { $_[0] . "" }
sub bump { $_ = 2.5 }
sub rows { my $n = $_[0]; my @r = map { my ($i, $t) = ($_, 0); $t += tri($i, $_) for 0 .. 2; $t } 0 .. $n; "@r" }
sub first { my $n = $_[0]; my @r = grep { my $k = $_; tri($k, 1) % 2 } 1 .. $n; "@r" }
sub clob { my $t = 0; for (1 .. 2) { bump(); $t += twice($_) } $t }
sub assigned { my $t = 0; for (1 .. 2) { $_ = $_ * 1.5; $t += half($_) } $t }
sub redone { my $t = 0; for (1 .. 2) { my $x = $_; if (!$done) { $done = 1; $_ = "7.5"; redo } $t += twice($x) } $t }
sub strrange { my $t = ""; for ('a' .. 'c') { $t .= len($_) } $t }
sub arr { my @a = (1.5, "2x", 3); my $t = ""; for (@a) { $t .= len($_) } $t }
sub numrange { my $t = 0; my $from = 1.5; for ($from .. 3.5) { $t += twice($_) } $t }
sub err { $@ =~ /^(.*) at .* line (\d+)\.$/ ? "$1 $2" : $@ }
print join(" ", w1(5), f1(9), e1(4), c1(1.5, 2.0), c1(2.0, 2.0), c1(5.5, 2.0), c2(-1.5), c2(2.5), u1(3), u1(0)), "\n";
print join(" ", i1(5, 3), i1(-7, 2), m1(7, 3), m1(-7, 3), m1(7, -3), l1(1.5, 2.0), l1(0.0, 2.5), l1(-1.5, 2.0), g1(9), n1(3, 4), d1(1.0, 4.0), p1(3)), "\n";
print join(" ", ov(3000000), ov(-5), cmp3(1, 2), cmp3(2, 2), cmp3(3, 2), rng(1, 4), rng(-2, 2), rng(3, 1)), "\n";
print join(" ", dw(3), lb(3), rd(3), fact(5), strs(2), alias(1, 1.5, 2.5), alias(0, 1.5, 2.5), nancmp(1.5, 2.5), nancmp(9**9**9 - 9**9**9, 1.5)), "\n";
print join(" ", rows(2), first(6), clob(), assigned(), redone(), strrange(), arr(), numrange()), "\n";
sub idiv { use integer; my $a = $_[0]; my $q = $a / $_[1]; $q + $a % $_[1] }
print join(", ", idiv(7, 2), (eval { idiv(1, 0) } // err()), (eval { m1(1, 0) } // err()), (eval { i1(1, 0); "ok" } // err())), "\n";
EOF
my $control_out = <<'EOF';
5.5 17 5.5 0.5 0 7 1.5 2.5 12 5.5
-18 26 50 51 47 4.5 2.5 -1.5 20 21.5 0.25 5.5
8553255926290448383 -250 -2 0 2 10 0 0
6.5 10.5 8.5 120 20.5 7 6 -0.5 -9.5
4 10 19 1 4 5 10 2.25 19 abc 1.52x3 12
4, Illegal division by zero 45, Illegal modulus zero 10, ok
EOF
chomp $control_out;
ctest(8, '^'.quotemeta($control_out).'$', "CC,-O2", $base,
      $control, "direct subs with branches, loops and integers");
