{ package OL_MOD;
  use overload q{""} => sub { $_[0][0] },
    q{.} => sub { my ($a1, $a2) = @_;
                  $a1 = $a1->[0] if ref $a1; $a2 = $a2->[0] if ref $a2;
                  my $s = "$a1$a2"; $s =~ s/x_var/y_var/; bless [ $s ] };
}
BEGIN { overload::constant qr => sub { bless [ $_[0] ], 'OL_MOD' } }
$::y_var =
$::y_var = "XYZ";
my $x_var = "abc";
my $y_var = "xyz";
use re 'eval';
print "xyz" =~ m{^(??{ $x_var })$} ? "ok" : "nok";
