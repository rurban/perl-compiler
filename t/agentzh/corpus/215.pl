use open OUT => ':encoding(cp1252)';
open my $fh, ">", \my $buf or die "open: $!";
print $fh "\x{e9}";
close $fh;
printf "len=%d ord=%d", length($buf), ord($buf);
