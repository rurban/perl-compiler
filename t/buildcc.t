# -*- cperl -*-
# t/buildcc.t - buildcc -m, build a program and its modules as shared
# libraries, and update only the changed ones [GH #340]

use strict;
use Config;
my @plan;
BEGIN {
  @plan = (tests => 16);
  push @INC, 't';
  require TestBC;
  my $make = $Config{make} || 'make';
  if ($Config{usedl} ne 'define') {
    @plan = (skip_all => "perlcc -m needs usedl");
  }
  elsif ($^O =~ /^(MSWin32|cygwin|msys|VMS)$/) {
    @plan = (skip_all => "perlcc -m not yet tested on $^O");
  }
  elsif ($] < 5.010) {
    @plan = (skip_all => "perlcc -m not yet tested with $]");
  }
  elsif (!grep { -x "$_/$make" } split /:/, $ENV{PATH}) {
    @plan = (skip_all => "no $make");
  }
}
use Test::More @plan;
use File::Path qw(mkpath rmtree);

my $X = $^X =~ m/\s/ ? qq{"$^X"} : $^X;
my $d = "bcc$$";
my $pcc = "$d/pcc";
my $dlext = $Config{dlext};
my $err = "$d/err";
my $Mblib = Mblib;
(my $buildcc = perlcc) =~ s/perlcc$/buildcc/;
$buildcc = "$X -I$d/lib $Mblib $buildcc";
my $exe = "$d/app";
my $base_so = "$pcc/auto/BccT/Base/Base.$dlext";
my $mod_so  = "$pcc/auto/BccT/Mod/Mod.$dlext";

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
# all files are older than now
sub age {
  my ($secs, @files) = @_;
  my $t = time - $secs;
  utime $t, $t, @files;
}
sub mtime { (stat $_[0])[9] || 0 }
END { rmtree($d) if $d and -d $d and !$ENV{PERLCC_KEEP} }

mkpath("$d/lib/BccT");
sub base_pm {
  my $greeting = shift;
  writefile("$d/lib/BccT/Base.pm", <<"EOF");
package BccT::Base;
use strict;
sub greeting { "$greeting" }
1;
EOF
}
base_pm("hello");
writefile("$d/lib/BccT/Mod.pm", <<'EOF');
package BccT::Mod;
use strict;
use Carp ();
use BccT::Base;
our @ISA = ('BccT::Base');
my $calls = 0;
sub greet {
  my ($class, $who) = @_;
  Carp::croak("nobody to greet") unless defined $who;
  $calls++;
  return $class->greeting . " $who";
}
sub calls { $calls }
1;
EOF
writefile("$d/app.pl", <<'EOF');
use strict;
use BccT::Mod;
print BccT::Mod->greet("world"), " ", BccT::Mod->greet("again"), " ", BccT::Mod::calls(), "\n";
EOF
my @src = ("$d/app.pl", "$d/lib/BccT/Base.pm", "$d/lib/BccT/Mod.pm");
age(300, @src);

TODO: {
  local $TODO = "perlcc -m not yet tested with ithreads" if $Config{useithreads};

  run_ok("$buildcc -m --pccdir $pcc -o $exe $d/app.pl", "buildcc -m app.pl");
  ok(-s "$d/app.mak", "app.mak");
  ok(-s $base_so && -s "$pcc/BccT/Base.pm", "compiled BccT::Base");
  ok(-s $mod_so && -s "$pcc/BccT/Mod.pm", "compiled BccT::Mod");
  ok(!-e "$pcc/Carp.pm" && !-e "$pcc/strict.pm", "but no core modules");
  is(`$exe 2>&1`, "hello world hello again 2\n", "run the executable");
  my $mak = '';
  if (open my $fh, '<', "$d/app.mak") { local $/; $mak = <$fh>; close $fh; }
  like($mak, qr{^\Q$exe\E: \Q$d/app.pl\E .*BccT/Base/Base\.\Q$dlext\E .*BccT/Mod/Mod\.\Q$dlext\E}m,
       "the executable depends on the script and the compiled modules");

  # nothing changed. The built files are not made older: the executable
  # depends on the core modules of the script too, and a perl which was
  # installed a minute ago, as in a CI job, would be newer than them.
  my @built = ($exe, $base_so, $mod_so, "$pcc/BccT/Base.pm", "$pcc/BccT/Mod.pm");
  my %old = map { $_ => mtime($_) } @built;
  sleep 2; # a file which is built again has another mtime
  run_ok("$buildcc -m --pccdir $pcc -o $exe $d/app.pl", "buildcc -m again");
  is_deeply({ map { $_ => mtime($_) } @built }, \%old, "nothing to do");

  # one module changed, 2 seconds after it was compiled
  base_pm("hi");
  run_ok("$buildcc -m --pccdir $pcc -o $exe $d/app.pl", "buildcc -m with a changed module");
  ok(mtime($base_so) > $old{$base_so}, "recompiled the changed module");
  is(mtime($mod_so), $old{$mod_so}, "but not the unchanged module");
  ok(mtime($exe) > $old{$exe}, "and the executable");
  is(`$exe 2>&1`, "hi world hi again 2\n", "run the changed executable");
}

# without -m pass thru perlcc
my $pass = "$d/pass" . ($^O =~ /MSWin32|cygwin|msys/ ? ".exe" : "");
run_ok(qq($buildcc -o $pass -e "print q(ok)"), "buildcc -o file -e");
is(`$pass 2>&1`, "ok", "passed thru perlcc");
