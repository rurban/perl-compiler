sub greet { "hi" . $_[0] }
my $d = greet(1);
my $e = eval 'greet(2)';
my $x = exists $main::{greet} ? 1 : 0;
print "$d/$e/$x";
