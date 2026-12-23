use Attribute::Handlers; our @log;
sub Loud :ATTR(SCALAR) { push @log, "S" . (ref $_[1] ? *{$_[1]}{NAME} : $_[1]) }
sub LoudA :ATTR(ARRAY) { push @log, "A" }
sub LoudH :ATTR(HASH) { push @log, "H" }
sub LoudR :ATTR(SCALAR,RAWDATA) { push @log, "R" . (ref $_[4] ? "ref" : $_[4]) }
our $g :Loud;
for my $i (1, 2) { my $x :Loud; my @a :LoudA; my %h :LoudH; my $r :LoudR(1,2); }
print join(",", @log), "\n";
