use open qw(:std :encoding(UTF-8));
print join(" ", map { my $h = $_; scalar grep { /^encoding|^utf8$/ } PerlIO::get_layers($h) } *STDOUT, *STDERR), "\n";
