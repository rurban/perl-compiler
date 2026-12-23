# -*- cperl -*-
# t/perlcc_m.t - perlcc -m, compile a module to a shared library [GH #340]
# Load the compiled modules into perl and into a compiled program.

use strict;
use Config;
my @plan;
BEGIN {
  @plan = (tests => 19);
  push @INC, 't';
  require TestBC;
  if ($Config{usedl} ne 'define') {
    @plan = (skip_all => "perlcc -m needs usedl");
  }
  elsif ($^O =~ /^(MSWin32|cygwin|msys|VMS)$/) {
    @plan = (skip_all => "perlcc -m not yet tested on $^O");
  }
  elsif ($] < 5.010) {
    @plan = (skip_all => "perlcc -m not yet tested with $]");
  }
}
use Test::More @plan;
use File::Path qw(mkpath rmtree);

my $X = $^X =~ m/\s/ ? qq{"$^X"} : $^X;
my $d = "pccm$$";       # lowercase, see the module name detection
my $pcc = "$d/pcc";
my $dlext = $Config{dlext};
my $err = "$d/err";
my $Mblib = Mblib;
my $perlcc = "$X -I$d/lib $Mblib ".perlcc;
my $ccinc = -f 'cc_runtime.h' ? ' -I.' : '';

sub writefile {
  my ($file, $content) = @_;
  open my $fh, '>', $file or die "$file: $!";
  print $fh $content;
  close $fh;
}
sub errors {
  return '' unless -s $err and open my $fh, '<', $err;
  local $/;
  return scalar <$fh>;
}
sub run_ok {
  my ($cmd, $name) = @_;
  my $rc = system("$cmd >$err 2>&1");
  ok($rc == 0, $name) or diag("$cmd\n".errors());
}
END { rmtree($d) if $d and -d $d and !$ENV{PERLCC_KEEP} }

mkpath("$d/lib/PccT");
writefile("$d/lib/PccT/Base.pm", <<'EOF');
package PccT::Base;
use strict;
use warnings;
our $VERSION = '1.01';
my $objects = 0;
sub new {
    my ($class, %args) = @_;
    $objects++;
    return bless { name => 'none', %args }, $class;
}
sub name    { $_[0]->{name} }
sub objects { $objects }
sub describe {
    my $self = shift;
    return sprintf("%s(%s)", ref $self, $self->name);
}
sub DESTROY { $objects-- }
1;
EOF
writefile("$d/lib/PccT/Mod.pm", <<'EOF');
package PccT::Mod;
use strict;
use warnings;
use Carp;
use Exporter 'import';
use PccT::Base;
use constant FACTOR => 3;
our @ISA = ('PccT::Base');
our @EXPORT_OK = qw(triple join_sorted %registry $counter);
our $VERSION = '0.03';
our %registry = (init => 1);
our $counter = 10;
my @log;

sub triple { my $n = shift; croak "no number given" unless defined $n; $counter++; $n * FACTOR }
sub join_sorted { join ",", sort { $a cmp $b } @_ }
sub describe {
    my $self = shift;
    my $base = $self->SUPER::describe();
    push @log, $base;
    return "Mod:$base";
}
sub log_count { scalar @log }
sub matcher { my $re = shift; return sub { $_[0] =~ /^$re(\d+)$/ ? $1 : undef } }
sub helper { PccT::Mod::Helper::twice($_[0]) }

package PccT::Mod::Helper;
sub twice { $_[0] x 2 }

package PccT::Mod;
$registry{body} = triple(2);
END { print "END PccT::Mod $counter\n" }
1;
EOF
writefile("$d/app.pl", <<'EOF');
use strict;
use warnings;
use PccT::Mod qw(triple join_sorted %registry $counter);
my $o = PccT::Mod->new(name => 'x');
print triple(7), " ", join_sorted(qw(b c a)), " $counter\n";
print $o->describe, " ", $o->name, " ", PccT::Base::objects(), " ", PccT::Mod::log_count(), "\n";
print join(",", map { "$_=$registry{$_}" } sort keys %registry), "\n";
print PccT::Mod::matcher("ab")->("ab42"), " ", PccT::Mod::helper("z"), " ",
  PccT::Mod->VERSION, " ", $PccT::Base::VERSION, "\n";
print eval { triple(); 1 } ? "not ok" : "croak: " . ($@ =~ /^no number given at / ? "ok" : $@), "\n";
print PccT::Mod->can('describe') == \&PccT::Mod::describe ? "can ok\n" : "can nok\n";
undef $o;
print PccT::Base::objects(), "\n";
print "main done\n";
EOF
my $expected = <<'EOF';
21 a,b,c 12
Mod:PccT::Mod(x) x 1 1
body=6,init=1
42 zz 0.03 1.01
croak: ok
can ok
0
main done
END PccT::Mod 12
EOF

is(`$X -I$d/lib $d/app.pl 2>&1`, $expected, "uncompiled");

# the module name is detected from the path
run_ok("$perlcc -m --pccdir $pcc $d/lib/PccT/Base.pm", "perlcc -m Base.pm");
ok(-s "$pcc/auto/PccT/Base/Base.$dlext", "auto/PccT/Base/Base.$dlext");
ok(-s "$pcc/PccT/Base.pm", "the PccT/Base.pm loader");
run_ok("$perlcc -mPccT::Mod --pccdir $pcc $d/lib/PccT/Mod.pm", "perlcc -mPccT::Mod Mod.pm");
ok(-s "$pcc/auto/PccT/Mod/Mod.$dlext", "auto/PccT/Mod/Mod.$dlext");
ok(-s "$pcc/PccT/Mod.pm", "the PccT/Mod.pm loader");

TODO: {
  local $TODO = "perlcc -m not yet tested with ithreads" if $Config{useithreads};

  # no lib, the dependency PccT::Base is also loaded from pcc
  is(`$X -I$pcc $d/app.pl 2>&1`, $expected, "perl with the compiled modules");
  like(`$X -I$pcc -MPccT::Mod -e "print join q( ), sort keys %B::C::Pcc::packages" 2>$err`,
       qr/^PccT::Base PccT::Mod PccT::Mod::Helper/, "registered the compiled packages")
    or diag(errors());
  is(`$X -I$pcc -MPccT::Mod -e "print join q( ), sort grep { /^[a-zA-Z]\\w*\$/ } keys %main::" 2>$err`,
     `$X -I$d/lib -MPccT::Mod -e "print join q( ), sort grep { /^[a-zA-Z]\\w*\$/ } keys %main::" 2>$err`,
     "no other symbols in main::");
  like(`$X -I$pcc -e "use PccT::Mod; print \\\$INC{q(PccT/Mod.pm)}"`, qr{^\Q$pcc/PccT/Mod.pm\E},
       "loaded from pccdir");

  # a compiled program does not contain the compiled modules
  my $exe = "$d/app" . ($^O =~ /MSWin32|cygwin|msys/ ? ".exe" : "");
  run_ok("$X -I$pcc -I$d/lib $Mblib ".perlcc." -S -o $exe $d/app.pl", "perlcc app.pl");
  is(`$exe 2>&1`, $expected, "compiled program with the compiled modules");
  my $c = '';
  if (open my $fh, '<', "$exe.c") { local $/; $c = <$fh>; close $fh; }
  ok($c =~ /require PccT::Mod;/, "the modules are loaded at run-time");
  ok($c !~ /"Mod:"/, "and not compiled in");

  # a failed compile leaves no stale shared library
  system("$perlcc --Wc=-Dperl_init=1 -m --pccdir $pcc $d/lib/PccT/Base.pm >$err 2>&1");
  ok(!-e "$pcc/auto/PccT/Base/Base.$dlext" && !-e "$pcc/PccT/Base.pm",
     "no stale module after a failed compile");
}

# B::CC
writefile("$d/lib/PccT/Func.pm", <<'EOF');
package PccT::Func;
use strict;
our $VERSION = '0.02';
our @list = (1,2,3);
my $count = 0;
sub hello { my $n = shift; $count++; return "hello $n" }
sub count { $count }
sub sum { my $s = 0; $s += $_ for @list, @_; $s }
1;
EOF
run_ok("$perlcc$ccinc -O -m --pccdir $pcc $d/lib/PccT/Func.pm", "perlcc -O -m Func.pm");
ok(-s "$pcc/auto/PccT/Func/Func.$dlext", "auto/PccT/Func/Func.$dlext");
TODO: {
  local $TODO = "perlcc -m not yet tested with ithreads" if $Config{useithreads};
  is(`$X -I$pcc -MPccT::Func -e "print PccT::Func::hello(q(w)), PccT::Func::hello(2), PccT::Func::count(), PccT::Func::sum(4), \\\$PccT::Func::VERSION" 2>&1`,
     "hello whello 22100.02", "perl with the B::CC compiled module");
}
