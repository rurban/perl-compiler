#! /usr/bin/env perl
my $keep_pl       = 0;	# set it to keep the src pl files
my $keep_plc      = 0;	# set it to keep the bytecode files
my $keep_plc_fail = 1;	# set it to keep the bytecode files on failures
my $do_coverage   = $ENV{TEST_COVERAGE}; # do bytecode insn coverage
my $verbose       = $ENV{TEST_VERBOSE}; # better use t/testplc.sh for debugging
use Config;
# Debugging Note: perl5.6.2 has no -Dvl, use -D260 (256+4) instead. v mapped to f

BEGIN {
  if ($^O eq 'VMS') {
    print "1..0 # skip - Bytecode/ByteLoader doesn't work on VMS\n";
    exit 0;
  }
  if ($ENV{PERL_CORE}) {
    @INC = ('t', '../../lib');
  } else {
    unshift @INC, 't', "blib/arch", "blib/lib";
  }
  if (($Config{'extensions'} !~ /\bB\b/) ){
    print "1..0 # Skip -- Perl configured without B module\n";
    exit 0;
  }
  require B::C::Config;
  if ($] > 5.021006 and !$B::C::Config::have_byteloader) {
    print "1..0 # Skip -- perl5.22 broke ByteLoader, fixed with cperl #438\n";
    exit 0;
  }
  require TestBC; # for run_perl()
}
use strict;
my $PERL56  = ( $] <  5.008001 );
my $PERL518 = ( $] >  5.017006 );
my $DEBUGGING = ($Config{ccflags} =~ m/-DDEBUGGING/);
my $ITHREADS  = $Config{useithreads};
my $MULTI     = $Config{usemultiplicity};
my $AUTHOR    = -d '.svn' or -d '.git';

my @tests = tests();
my $numtests = $#tests+1;
$numtests++ if $DEBUGGING and $do_coverage;

print "1..$numtests\n";

my $cnt = 1;
my $test;
my %insncov; # insn coverage
if ($DEBUGGING) {
  # op coverage either via Assembler debug, or via ByteLoader -Dv on a -DDEBUGGING perl
  if ($do_coverage) {
    use B::Asmdata q(@insn_name);
    $insncov{$_} = 0 for 0..@insn_name;
  }
}
my @todo = (); # 33 fixed with r802, 44 <5.10 fixed later, 27 fixed with r989
@todo = (3,6,8..10,12,15,16,18,26..28,31,33,35,38,41..43,46,50)
  if $] < 5.007; # CORE failures, our Bytecode 56 compiler not yet backported
#44 fixed by moving push_begin upfront
push @todo, (21,24..26,28,33,38..39) if $^O eq 'solaris' and $] eq '5.008008';
push @todo, (43)   if $] >= 5.008004 and $] <= 5.008008;
push @todo, (7)    if $] >= 5.008004 and $] < 5.008008 and $ITHREADS;
push @todo, (11)   if $] > 5.008005 and $] < 5.010;
push @todo, (27)   if $] >= 5.010 and $] < 5.022 and !$ITHREADS; # passes with 5.22 - 5.44
push @todo, (32)   if $] > 5.011 and $] < 5.013008; # 2x del_backref fixed with r790
# cannot store labels on windows 5.12: 21
push @todo, (21) if $^O =~ /MSWin32|cygwin|AIX/ and $] > 5.011003 and $] < 5.013;
push @todo, (46) if $] >= 5.012 and $] < 5.018;
#push @todo, (41..43) if $] >= 5.010; #freebsd
#push @todo, (7, 17..18, 21, 30, 35) if $] >= 5.018 and $ITHREADS;
push @todo, (9,10,12,42,43) if $] >= 5.018 and $] < 5.022; # fixed with cperl #438
# The blocks of agentzh's fork, 109-395, which still fail. With perl 5.44
# and cperl 5.32. Mostly single cases: deleted stashes, XSUBs installed by
# hand, the std handles opened by a BEGIN block, $~ and $= of STDOUT.
push @todo, (157,275,276,279,280,285,289,291,293,
             297,298,300,302,303,305,308,310..313,321,324,330,
             333..336,345..347,350,352,356..358,361,363,370,
             373..380,383,385,387..390,393,394);
push @todo, $Config{usecperl} ? (253,281,317,386)
                              : (269,286,287,294..296,299,306,309,315,319);
# The each warning of a hash of BEGIN. They depend on the hash seed, and
# are skipped when perl itself does not warn.
push @todo, (382,384);

my @skip = ();
#push @skip, (27,32,42..43) if !$ITHREADS;

my %todo = map { $_ => 1 } @todo;
my %skip = map { $_ => 1 } @skip;
my $Mblib = $] >= 5.008 ? "-Iblib/arch -Iblib/lib" : ""; # test also the CORE B in older perls?
my $backend = $PERL56 ? 'Bytecode56' : 'Bytecode,-H';
unless ($Mblib) { # check for -Mblib from the testsuite
  if (grep { m{blib(/|\\)arch$} } @INC) {
    $Mblib = "-Iblib/arch -Iblib/lib";  # force -Mblib via cmdline, but silent!
  }
}
else {
  $backend = "-qq,$backend" if !$ENV{TEST_VERBOSE} and !$PERL56;
}
# $backend .= ",-fno-fold,-fno-warnings" if $] >= 5.013005;

#$Mblib = '' if $] < 5.007; # override harness on 5.6. No Bytecode for 5.6 for now.
for (@tests) {
  my $todo = $todo{$cnt} ? "#TODO " : "#";
  my ($got, @insn);
  unless (defined $_) { # 51-108, see TestBC::tests
    print "ok $cnt # skip hole\n";
    next;
  }
  if ($todo{$cnt} and $skip{$cnt} and !$AUTHOR) {
    print sprintf("ok %d # skip\n", $cnt);
    next;
  }
  my ($script, $expect) = split />>>+\n/;
  $expect =~ s/\n$//;
  if ($cnt == 4 and $] >= 5.018) {
    $expect = "zz" . $expect;
  }
  # The blocks of agentzh's fork: some are bigger, some print to stderr
  my $corpus = $cnt > 108;
  $test = "bytecode$cnt.pl";
  open T, ">", $test; print T $script; print T "\n"; close T;
  unlink "${test}c" if -e "${test}c";
  if ($corpus) { # and some need another perl
    $got = run_perl(nolib    => $ENV{PERL_CORE} ? 0 : 1,
                    stderr   => 1,
                    timeout  => 30,
                    progfile => $test);
    unless (! $? and $got =~ /^$expect$/) {
      print "ok $cnt # skip not with perl $]\n";
      next;
    }
  }
  $? = 0;
  $got = run_perl(switches => [ "$Mblib -MO=$backend,-o${test}c" ],
		  verbose  => $verbose, # for DEBUGGING
		  nolib    => $ENV{PERL_CORE} ? 0 : 1, # include ../lib only in CORE
		  stderr   => $PERL56 ? 1 : 0, # capture "bytecode.pl syntax ok"
		  timeout  => $corpus ? 120 : 10,
		  progfile => $test);
  my $Byteloader = $PERL56 ? " -MByteLoader" : "";
  unless ($?) {
    # test coverage if -Dv is allowed
    if ($do_coverage and $DEBUGGING) {
      my $cov = run_perl(progfile => "${test}c", # run the .plc
			 nolib    => $ENV{PERL_CORE} ? 0 : 1,
			 stderr   => 1,
			 timeout  => 20,
			 switches => [ "$Mblib -Dv $Byteloader" ]);
      for (map { /\(insn (\d+)\)/ ? $1 : undef }
	     grep /\(insn (\d+)\)/, split(/\n/, $cov)) {
	$insncov{$_}++;
      }
    }
    $? = 0;
    $got = run_perl(progfile => "${test}c", # run the .plc
                    verbose  => $ENV{TEST_VERBOSE}, # for debugging
		    nolib    => $ENV{PERL_CORE} ? 0 : 1,
		    stderr   => ($PERL56 or $corpus) ? 1 : 0,
		    timeout  => $corpus ? 60 : 5,
                    switches => [ "$Mblib $Byteloader" ]);
    unless ($?) {
      if ($got =~ /^$expect$/) {
	print "ok $cnt", $todo eq '#' ? "\n" : "$todo\n";
	next;
      } else {
        # test failed, double check uncompiled
        my $plain = run_perl(verbose  => $ENV{TEST_VERBOSE}, # for debugging
                        nolib    => $ENV{PERL_CORE} ? 0 : 1, # include ../lib only in CORE
                        stderr   => 1, # to capture the "ccode.pl syntax ok"
                        timeout  => $corpus ? 30 : 5,
                        progfile => $test);
        if (! $? and $plain =~ /^$expect$/) {
          $keep_plc = $keep_plc_fail unless $keep_plc;
          print "not ok $cnt $todo wanted: ", oneline($expect), ", got: ", oneline($got), "\n";
          next;
        } else {
          print "ok $cnt # skip also fails uncompiled\n";
          next;
        }
      }
    }
  }
  print "not ok $cnt $todo wanted: ", oneline($expect), ", \$\? = $?, got: ", oneline($got), "\n";
} continue {
  1 while unlink($keep_pl ? () : $test,
                 ($keep_plc and $cnt <= 108) ? () : "${test}c");
  $cnt++;
}

# The output of a block may have lines as "ok 1": not as lines of this test
sub oneline {
  my $s = shift;
  $s = '' unless defined $s;
  $s =~ s/\n/\\n/g;
  return length $s > 300 ? substr($s, 0, 300) . "..." : $s;
}

# DEBUGGING coverage test, see STATUS for the missing test ops.
# The real coverage tests are in asmdata.t
if ($do_coverage and $DEBUGGING) {
  my $zeros = '';
  use B::Asmdata q(@insn_name);
  for (0..$#insn_name) { $zeros .= ($insn_name[$_]."($_) ") unless $insncov{$_} };
  if ($zeros) { print "not ok ",$cnt++," # TODO no coverage for: $zeros"; }
  else { print "ok ",$cnt++," # TODO coverage unexpectedly passed";}
}
