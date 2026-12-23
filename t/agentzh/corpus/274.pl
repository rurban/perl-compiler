use strict; use warnings;
our @w;
BEGIN { $SIG{__WARN__} = sub { push @w, @_ } }
{
    no warnings;
    use warnings qw(uninitialized);
    my $u;
    my $x = "a" . $u;
}
print scalar(@w), " ", ($w[0] =~ /^Use of uninitialized value/ ? "match" : "nomatch"), "\n";
