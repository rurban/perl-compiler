# The test programs of agentzh's B::C fork which failed with B::C 1.58_03,
# with perl 5.44 or cperl 5.32: t/agentzh/corpus/N.pl with its expected
# output as regex in N.exp, numbered as the blocks of his t/TESTS.
# t/agentzh/TODO has the backends which still fail a block.
package Corpus;
use strict;
use Config;
use File::Spec;

my $dir = File::Spec->catdir( 't', 'agentzh' );
my $cperl = $Config{usecperl} ? '-cperl' : '';

sub blocks {
  my @n = map { m{(\d+)\.pl$} ? $1 : () } glob("$dir/corpus/*.pl");
  if ( my $only = $ENV{BC_BLOCKS} ) {    # BC_BLOCKS=60,100-110
    my %only;
    for ( split /,/, $only ) {
      my ( $from, $to ) = /^(\d+)(?:-(\d+))?$/ or next;
      $only{$_} = 1 for $from .. ( $to || $from );
    }
    @n = grep { $only{$_} } @n;
  }
  return sort { $a <=> $b } @n;
}

sub slurp {
  my $file = shift;
  open my $fh, '<', $file or return '';
  local $/;
  my $s = <$fh>;
  return defined $s ? $s : '';
}

sub source   { "$dir/corpus/$_[0].pl" }
sub expected { slurp("$dir/corpus/$_[0].exp") }

# The blocks which are expected to fail with a backend: bc or c
sub todo {
  my $backend = shift() . $cperl;
  my %todo;
  open my $fh, '<', "$dir/TODO" or return \%todo;
  while (<$fh>) {
    next if /^#/;
    chomp;
    my ( $n, $backends ) = split /\t/;
    $todo{$n} = 1 if grep { $_ eq $backend } split /,/, $backends || '';
  }
  return \%todo;
}

# The output of a command with stderr, and its exit status. With a timeout.
sub run {
  my ( $timeout, @cmd ) = @_;
  my $cmd = join( ' ', @cmd ) . ' 2>&1';
  $cmd .= ' </dev/null' unless $^O eq 'MSWin32';
  my ( $out, $status );
  eval {
    local $SIG{ALRM} = sub { die "timeout\n" };
    alarm $timeout if $^O ne 'MSWin32';
    $out    = `$cmd`;
    $status = $?;
    alarm 0;
  };
  return ( "timeout", -1 ) if $@;
  return ( $out, $status );
}

sub matches {
  my ( $out, $n ) = @_;
  my $exp = expected($n);
  return $out =~ /^$exp$/;
}

# If perl itself prints the expected output: not with a block for a newer perl
sub runnable {
  my $n = shift;
  my ( $out, $status ) = run( 30, $^X, source($n) );
  return !$status && matches( $out, $n );
}

sub perl { return ( $^X, '-Iblib/arch', '-Iblib/lib' ) }

1;
