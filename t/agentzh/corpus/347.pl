BEGIN { $main::{Qs} = *{"main::SIG"}; $main::{Qb} = *{"main::!"}; $main::{Qr} = *{"main::/"}; $main::{Qg} = *{"main::BEGIN"} }
my @n = map { *{$main::{$_}}{NAME} } qw(Qs Qb Qr Qg);
print join("", map { $n[$_] eq (qw(SIG ! / BEGIN))[$_] ? 1 : 0 } 0 .. 3), \%{*{$main::{Qs}}{HASH}} == \%SIG ? 1 : 0, ${*{$main::{Qr}}{SCALAR}} eq "\n" ? 1 : 0, exists $INC{"Errno.pm"} ? 1 : 0, "\n";
