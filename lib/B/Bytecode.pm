# B::Bytecode.pm - The bytecode compiler (.plc), loaded by ByteLoader
#
# Copyright (c) 1994-1999 Malcolm Beattie. All rights reserved.
# Copyright (c) 2003 Enache Adrian. All rights reserved.
# Copyright (c) 2008-2011 Reini Urban <rurban@cpan.org>. All rights reserved.
# Copyright (c) 2011-2015 cPanel Inc. All rights reserved.
# This module is free software; you can redistribute and/or modify
# it under the same terms as Perl itself.

# Reviving 5.6 support here is work in progress, and not yet enabled.
# So far the original is used instead, even if the list of failed tests
# with the old 5.6. compiler is impressive: 3,6,8..10,12,15,16,18,25..28.

package B::Bytecode;

our $VERSION = '1.18';

use 5.008;
use B qw( main_cv main_root main_start
	  begin_av init_av end_av cstring comppadlist
	  OPf_SPECIAL OPf_STACKED OPf_MOD OPf_KIDS
	  OPpLVAL_INTRO SVf_READONLY SVf_ROK );
use B::Assembler qw(asm newasm endasm);

BEGIN {
  if ( $] < 5.009 ) {
    require B::Asmdata;
    B::Asmdata->import(qw(@specialsv_name @optype));
    eval q[
      sub SVp_NOK() {}; # unused
      sub SVf_NOK() {}; # unused
     ];
  }
  else {
    B->import(qw(SVp_NOK SVf_NOK @specialsv_name @optype));
  }
  if ( $] > 5.007 ) {
    B->import(qw(defstash curstash inc_gv dowarn
		 warnhook diehook SVt_PVGV
		 SVf_FAKE));
  } else {
    B->import(qw(walkoptree));
  }
  if ($] > 5.017) {
    B->import('SVf_IsCOW');
  } else {
    eval q[sub SVf_IsCOW() {};]; # unused
  }
  if ($] > 5.021006) {
    B->import('SVf_PROTECT');
  } else {
    eval q[sub SVf_PROTECT() {};]; # unused
  }
  if ( $] >= 5.017005 ) {
    @B::PAD::ISA = ('B::AV');
  }
}
use strict;
use Config;
use B::Concise;

#################################################

my $PERL56  = ( $] <  5.008001 );
my $PERL510 = ( $] >= 5.009005 );
my $PERL512 = ( $] >= 5.011 );
#my $PERL514 = ( $] >= 5.013002 );
my $PERL518 = ( $] >= 5.017006 );
my $PERL520 = ( $] >= 5.019002 );
my $PERL522 = ( $] >= 5.021005 );
my $DEBUGGING = ($Config{ccflags} =~ m/-DDEBUGGING/);
our ($quiet, $includeall, $savebegins, $T_inhinc);
my ( $varix, $opix, %debug, %walked, %files, %mainfile, @multi_protos, @late_regcomp, @isa_avs, @cloop,
     %oplisted, $fat_ops,
     @readonly_stashes );
my %strtab  = ( 0, 0 );
my %svtab   = ( 0, 0 );
my %optab   = ( 0, 0 );
my %spectab = $PERL56 ? () : ( 0, 0 ); # we need the special Nullsv on 5.6 (?)
my $tix     = $PERL56 ? 0 : 1;
my %ops     = ( 0, 0 );
my @packages;    # list of packages to compile. 5.6 only
our $curcv;

# sub asm ($;$$) { }
sub nice ($) { }
sub nice1 ($) { }

my %optype_enum;
my ($SVt_PVGV, $SVf_FAKE, $POK);
if ($PERL56) {
  *dowarn = sub {};
  $SVt_PVGV = 13;
  $SVf_FAKE = 0x00100000;
  $POK = 0x00040000 | 0x04000000;
  sub MAGICAL56 { $_[0]->FLAGS & 0x000E000 } #(SVs_GMG|SVs_SMG|SVs_RMG)
} else {
  no strict 'subs';
  $SVt_PVGV = SVt_PVGV;
  $SVf_FAKE = SVf_FAKE;
}

{ # block necessary for caller to work
  my $caller = caller;
  if ( $] > 5.017 and $] < 5.019004 and ($caller eq 'O' or $caller eq 'Od' )) {
    require XSLoader;
    XSLoader::load('B::C'); # for op->slabbed... workarounds
  }
  if ( $] > 5.021) { # for op_aux
    require XSLoader;
    XSLoader::load('B::C');
  }
}

for ( my $i = 0 ; $i < @optype ; $i++ ) {
  $optype_enum{ $optype[$i] } = $i;
}

BEGIN {
  my $ithreads = defined $Config::Config{'useithreads'} && $Config::Config{'useithreads'} eq 'define';
  eval qq{
	sub ITHREADS() { $ithreads }
	sub VERSION() { $] }
    };
  die $@ if $@;
}

sub as_hex($) {$quiet ? undef : sprintf("0x%x",shift)}

# Fixes bug #307: use foreach, not each
# each is not safe to use (at all). walksymtable is called recursively which might add
# symbols to the stash, which might cause re-ordered rehashes, which will fool the hash
# iterator, leading to missing symbols.
# Old perl5 bug: The iterator should really be stored in the op, not the hash.
sub walksymtable {
  my ($symref, $method, $recurse, $prefix) = @_;
  my ($sym, $ref, $fullname);
  $prefix = '' unless defined $prefix;
  foreach my $sym ( sort keys %$symref ) {
    no strict 'refs';
    $ref = $symref->{$sym};
    $fullname = "*main::".$prefix.$sym;
    if ($sym =~ /::$/) {
      $sym = $prefix . $sym;
      if (svref_2object(\*$sym)->NAME ne "main::" && $sym ne "<none>::" && &$recurse($sym)) {
        walksymtable(\%$fullname, $method, $recurse, $sym);
      }
    } else {
      svref_2object(\*$fullname)->$method();
    }
  }
}

#################################################

# This is for -S commented assembler output
sub op_flags($) {
  return '' if $quiet;
  # B::Concise::op_flags($_[0]); # too terse
  # common flags (see BASOP.op_flags in op.h)
  my $x = shift;
  my (@v);
  push @v, "WANT_VOID"   if ( $x & 3 ) == 1;
  push @v, "WANT_SCALAR" if ( $x & 3 ) == 2;
  push @v, "WANT_LIST"   if ( $x & 3 ) == 3;
  push @v, "KIDS"        if $x & 4;
  push @v, "PARENS"      if $x & 8;
  push @v, "REF"         if $x & 16;
  push @v, "MOD"         if $x & 32;
  push @v, "STACKED"     if $x & 64;
  push @v, "SPECIAL"     if $x & 128;
  return join( ",", @v );
}

# This is also for -S commented assembler output
sub sv_flags($;$) {
  return '' if $quiet;
  return '' unless $debug{Comment};
  return 'B::SPECIAL' if $_[0]->isa('B::SPECIAL');
  return 'B::PADLIST' if $_[0]->isa('B::PADLIST');
  return 'B::PADNAMELIST' if $_[0]->isa('B::PADNAMELIST');
  return 'B::NULL'    if $_[0]->isa('B::NULL');
  my ($sv) = @_;
  my %h;

  # TODO: Check with which Concise and B versions this works. 5.10.0 fails.
  # B::Concise 0.66 fails also
  *B::Concise::fmt_line = sub { return shift };
  my $op = $ops{ $tix - 1 };
  if (ref $op and !$op->targ) { # targ assumes a valid curcv
    %h = B::Concise::concise_op( $op );
  }
  # Concise dies on CVs without GV (lexical and named subs)
  my $s = eval { B::Concise::concise_sv( $_[0], \%h, 0 ) };
  defined $s ? $s : B::class($_[0]);
}

sub pvstring($) {
  my $pv = shift;
  defined($pv) ? cstring( $pv . "\0" ) : "\"\"";
}

# True for a name which is no strconst argument. A strconst ends at a NUL:
# the name of *{"Foo\0A::bar"} is a pv with its length. And it is read into
# PL_tokenbuf, at most 128 bytes: the file glob of a long #line "name" got
# the end of its name (comp/parser.t 175).
sub no_strconst {
  my $name = shift;
  return 1 if $name =~ /\0/;
  utf8::encode($name) if utf8::is_utf8($name);
  return length($name) > 120;
}

# The glob with this name as new object
sub asm_gv_fetch {
  my $name = shift;
  if ( $PERL510 and no_strconst($name) ) {
    asm "newpv", pvstring $name;
    asm "gv_fetchpvn_flags", ( 1 << 7 ) | B::SVt_PVGV();    # GV_ADD
  }
  else {
    asm "gv_fetchpvx", cstring $name;
  }
}

sub pvix($) {
  my $str = pvstring shift;
  my $ix  = $strtab{$str};
  defined($ix) ? $ix : do {
    nice1 "-PV- $tix";
    B::Assembler::maxsvix($tix) if $debug{A};
    asm "newpv", $str;
    asm "stpv", $strtab{$str} = $tix;
    $tix++;
  }
}

sub B::OP::ix($) {
  my $op = shift;
  my $ix = $optab{$$op};
  defined($ix) ? $ix : do {
    nice "[" . $op->name . " $tix]";
    $ops{$tix} = $op;
    # Note: This left-shift 7 encoding of the optype has nothing to do with OCSHIFT
    # in opcode.pl
    # The counterpart is hardcoded in Byteloader/bytecode.h: BSET_newopx
    my $arg = $PERL56 ? $optype_enum{B::class($op)} : $op->size | $op->type << 7;
    my $opsize = $PERL56 ? '?' : $op->size;
    if (ref($op) eq 'B::OP') { # check wrong BASEOPs
      # [perl #80622] Introducing the entrytry hack, needed since 5.12,
      # fixed with 5.13.8 a425677
      #   ck_eval upgrades the UNOP entertry to a LOGOP, but B gets us just a
      #   B::OP (BASEOP).
      #   op->other points to the leavetry op, which is needed for the eval scope.
      if ($op->name eq 'entertry') {
	$opsize = $op->size + (2*$Config{ptrsize});
	$arg = $PERL56 ? $optype_enum{LOGOP} : $opsize | $optype_enum{LOGOP} << 7;
        warn "[perl #80622] Upgrading entertry from BASEOP to LOGOP...\n" unless $quiet;
        bless $op, 'B::LOGOP';
      } elsif ($op->name eq 'aelemfast') {
        if (0) {
          my $class = ITHREADS ? 'PADOP' : 'SVOP';
          my $type  = ITHREADS ? $optype_enum{PADOP} : $optype_enum{SVOP};
          $opsize = $op->size + $Config{ptrsize};
          $arg = $PERL56 ? $type : $opsize | $type << 7;
          warn "Upgrading aelemfast from BASEOP to $class...\n" unless $quiet;
          bless $op, "B::$class";
        }
      } elsif ($DEBUGGING) { # only needed when we want to check for new wrong BASEOP's
	# not with a CORE::GLOBAL::require of the program (op/override.t)
	if (defined &Opcodes::opclass or eval "CORE::require Opcodes;") {
	  my $class = Opcodes::opclass($op->type);
	  # Only the static classes of opcode.pl, in its order, which is not
	  # the one of @optype. Not the dynamic ones: PVOP_OR_SVOP (7),
	  # BASEOP_OR_UNOP (10), FILESTATOP, LOOPEXOP. A shift without args is a
	  # BASEOP, B is right: it was taken for a COP with a DEBUGGING perl.
	  if ($class > 0 and $class < 7) {
	    my $classname = (qw(OP UNOP BINOP LOGOP LISTOP PMOP SVOP))[$class];
            if ($classname) {
              my $name = $op->name;
              warn "Upgrading $name BASEOP to $classname...\n"  unless $quiet;
              bless $op, "B::".$classname;
            }
	  }
	}
      }
    }
    B::Assembler::maxopix($tix) if $debug{A};
    asm "newopx", $arg, sprintf( "$arg=size:%s,type:%d", $opsize, $op->type );
    asm "stop", $tix if $PERL56;
    $optab{$$op} = $opix = $ix = $tix++;
    $op->bsave($ix);
    $ix;
  }
}

sub B::SPECIAL::ix($) {
  my $spec = shift;
  my $ix   = $spectab{$$spec};
  defined($ix) ? $ix : do {
    B::Assembler::maxsvix($tix) if $debug{A};
    nice "[SPECIAL $tix]";
    asm "ldspecsvx", $$spec, $specialsv_name[$$spec];
    asm "stsv", $tix if $PERL56;
    $spectab{$$spec} = $varix = $tix++;
  }
}

# With ithreads the globs of the ops of the main program are in its pad,
# and this pad is saved with the first BEGIN block which is run again, as
# its outside: before the blocks run. Without threads these globs are
# saved with the ops, after all blocks. Loaded before the module of a block
# *alias = \&List::Util::max kept the stub of the XSUB, a declaration with
# attributes found no XSUB, and a sub of the program in the package of a
# module was redefined by it or became its XSUB. So for this pad a glob is
# only fetched, and gets its slots after the blocks, or when a block needs
# it.
my ( $begin_main_pad, %late_sv, @late_svs );

sub gv_late_ix {
  my $gv = shift;
  my $ix = $svtab{$$gv};
  return $ix if defined $ix;
  # not a glob copy, which is not fetched by its name
  return $gv->ix
    unless $gv->isGV_with_GP and ref( $gv->STASH ) eq 'B::HV' and !gv_is_copy($gv);
  my $name = $gv->STASH->NAME . "::" . $gv->NAME;
  $name =~ s/^main::(?=.+::\z)//;
  # nor the tied %!, %+ and %-, fetched as hash
  return $gv->ix if $name =~ /^main::[!+-]\z/ and ${ $gv->HV };
  nice "[GV $tix of the main pad]";
  B::Assembler::maxsvix($tix) if $debug{A};
  asm_gv_fetch($name);
  $late_sv{$$gv} = 1;
  push @late_svs, $gv;
  $svtab{$$gv} = $varix = $tix++;
}

# The same for the reference to a sub of the program, the stash entry of
# a sub without glob, which the gv op of a call has in the pad: a new SV,
# which gets its sub after the blocks.
sub rv_late_ix {
  my $sv = shift;
  my $ix = $svtab{$$sv};
  return $ix if defined $ix;
  nice "[" . B::class($sv) . " $tix of the main pad]";
  B::Assembler::maxsvix($tix) if $debug{A};
  asm "newsvx", $sv->FLAGS & 0xff;
  $late_sv{$$sv} = 1;
  push @late_svs, $sv;
  $svtab{$$sv} = $varix = $tix++;
}

# The sub of a pad entry which is the stash entry of this sub, a reference
# to it: since 5.22 a sub has no glob until one is needed, and with
# ithreads the gv op of a call has this stash entry in the pad.
sub pad_stash_entry_cv {
  my $sv = shift;
  return unless ref($sv) eq 'B::IV' and $sv->FLAGS & SVf_ROK;
  my $cv = $sv->RV;
  return unless $cv->isa('B::CV');
  my $name  = $cv->NAME_HEK;
  my $stash = $cv->STASH;
  return unless defined $name and $$stash and $stash->can('NAME');
  no strict 'refs';
  my $hv = \%{ $stash->NAME . "::" };
  return unless exists $hv->{$name} and ${ B::svref_2object( \$hv->{$name} ) } == $$sv;
  $cv;
}

sub B::SV::ix($) {
  my $sv = shift;
  my $ix = $svtab{$$sv};
  # only made for the main pad, see rv_late_ix
  $sv->bsave($ix) if defined $ix and %late_sv and delete $late_sv{$$sv};
  defined($ix) ? $ix : do {
    nice '[' . B::class($sv) . " $tix]";
    B::Assembler::maxsvix($tix) if $debug{A};
    my $flags = $sv->FLAGS;
    my $type = $flags & 0xff; # SVTYPEMASK
    # The PV is loaded without the offset of SvOOK, e.g. "labs" chopped
    # from "\"labs\"" in the attribute args of extern sub f() :symbol("labs")
    $flags &= ~0x02000000 if $PERL510 and grep { $type == $_ } 3, 5, 6, 7, 10; # SVf_OOK
    # Set TMP_on, MY_off, not to be tidied (test 48),
    # otherwise pad_tidy will set PADSTALE_on and assert. Since 5.16 TMP and STALE share the same bit.
    #if (ref $sv eq 'B::NULL' and $sv->REFCNT > 1 and $] >= 5.016) {
      # $flags |= 0x00020000;  # SvPADTMP_on
      # $flags &= ~0x00040000; # SvPADMY_off
    #}
    asm "newsvx", $flags,
     $debug{Comment} ? sprintf("type=%d,flags=0x%x,%s", $type, $flags, sv_flags($sv)) : '';
    asm "stsv", $tix if $PERL56;
    $svtab{$$sv} = $varix = $ix = $tix++;
    $sv->bsave($ix);
    $ix;
  }
}

#sub B::PAD::ix($) {
#  my $sv = shift;
#  #if ($PERL522) {
#  #  my $ix = $svtab{$$sv};
#  #  defined($ix) ? $ix : do {
#  #    nice '[' . B::class($sv) . " $tix]";
#  #    B::Assembler::maxsvix($tix) if $debug{A};
#  #    asm "newpadx", 0,
#  #      $debug{Comment} ? sprintf("pad_new(flags=0x%x)", 0) : '';
#  #    $svtab{$$sv} = $varix = $ix = $tix++;
#  #    $sv->bsave($ix);
#  #    $ix;
#  #  }
#  #} else {
#  if ($$sv) {
#    bless $sv, 'B::AV';
#    return $sv->B::SV::ix;
#  } else {
#    0
#  }
#}

# since 5.18
sub B::PADLIST::ix($) {
  my $padl = shift;
  my $ix = $svtab{$$padl};
  defined($ix) ? $ix : do {
    nice '[' . B::class($padl) . " $tix]";
    B::Assembler::maxsvix($tix) if $debug{A};
    asm "newpadlx", 0,
     $debug{Comment} ? sprintf("pad_new(flags=0x%x)", 0) : '';
    $svtab{$$padl} = $varix = $ix = $tix++;
    $padl->bsave($ix);
    $ix;
  }
}

sub B::PADNAME::ix {
  my $pn = shift;
  my $ix = $svtab{$$pn};
  defined($ix) ? $ix : do {
    my $pv = $pn->PVX;
    # the nameless [0] of a cperl typed sub, extern sub f() :int, has the
    # return type
    my $typed = !length($pv) && $Config{usecperl} && ${ $pn->TYPE };
    # &PL_padname_undef, the name of the temporaries: pushed as 0
    return 0 unless defined $pv or $typed;
    nice '[' . B::class($pn) . " $tix]";
    B::Assembler::maxsvix($tix) if $debug{A};
    # "" is &PL_padname_const, the name of the constants (threaded)
    if ($typed) {
      asm "newpadn_empty";
    } else {
      asm "newpadnx", cstring $pv;
    }
    $svtab{$$pn} = $varix = $ix = $tix++;
    $pn->bsave($ix) if length $pv or $typed;
    $ix;
  }
}

sub B::PADNAMELIST::ix {
  my $padnl = shift;
  if (!$PERL522) {
    return B::SV::ix(bless $padnl, 'B::AV');
  } else {
    my $ix = $svtab{$$padnl};
    defined($ix) ? $ix : do {
      nice '[' . B::class($padnl) . " $tix]";
      B::Assembler::maxsvix($tix) if $debug{A};
      my $max = $padnl->MAX;
      $max = 255 if $max > 255; # U8, just the preallocation
      asm "newpadnlx", $max,
        $debug{Comment} ? sprintf("size=%d, %s", $max+1, sv_flags($padnl)) : '';
      $svtab{$$padnl} = $varix = $ix = $tix++;
      $padnl->bsave($ix);
      $ix;
    }
  }
}

# The glob of the name of a glob in its stash, if there is one: the glob
# itself, or the one it is a copy of.
sub gv_named {
  my $gv = shift;
  no strict 'refs';
  my $stash = \%{ $gv->STASH->NAME . '::' };
  my $elem  = $gv->NAME;
  return unless exists $stash->{$elem} and ref \$stash->{$elem} eq 'GLOB';
  return B::svref_2object( \$stash->{$elem} );
}

sub B::GV::ix {
  my ( $gv, $desired ) = @_;
  my $ix = $svtab{$$gv};
  # only fetched for the main pad, see gv_late_ix: now with its slots
  my $late = ( defined $ix and %late_sv ) ? delete $late_sv{$$gv} : 0;
  ( defined $ix and !$late ) ? $ix : do {
    if ( $debug{G} and !$PERL510 ) {
      select *STDERR;
      eval "require B::Debug;";
      $gv->B::GV::debug;
      select *STDOUT;
    }
    if ( ( $PERL510 and $gv->isGV_with_GP )
      or ( !$PERL510 and !$PERL56 and $gv->GP ) )
    {    # only gv with gp
      my ( $svix, $avix, $hvix, $cvix, $ioix, $formix );
      # 510 without debugging misses B::SPECIAL::NAME
      my $name;
      if ( $PERL510
        and ( $gv->STASH->isa('B::SPECIAL') or $gv->isa('B::SPECIAL') ) )
      {
        $name = '_';
        nice '[GV] # "_"';
        return 0;
      }
      else {
        $name = $gv->STASH->NAME . "::"
          . ( B::class($gv) eq 'B::SPECIAL' ? '_' : $gv->NAME );
        # The glob of a stash without symbols, package kapow; creates it.
        # As main::kapow:: the stash is named main::kapow, as the class of
        # its objects and in its linear isa.
        $name =~ s/^main::(?=.+::\z)// if $PERL510;
      }
      # bless \*G, "Class"
      my $stashix = $PERL510 && $gv->FLAGS & 0x00100000 ? $gv->SvSTASH->ix : 0;
      # A glob copy in a scalar, my $g = *foo or use constant bar => *foo,
      # is not the glob of its stash. Fetched by name it was this glob,
      # with SVf_FAKE: an assignment to the scalar removed the glob of the
      # program, Undefined subroutine &main::5. It is a new SV, which
      # shares the GP of the glob as the assignment of it. Or with its own
      # GP, if the glob got another one since, as with undef *foo.
      # The copy as stash entry, $main::{x} = *Foo::x, has no SVf_FAKE
      # anymore when an op takes it as glob.
      my $copy_stashix;
      if ( $] >= 5.016 and ref( $gv->STASH ) eq 'B::HV' ) {
        my $real = gv_named($gv);
        if ( $real and $$real != $$gv and $real->isGV_with_GP and $real->GP == $gv->GP ) {
          my $realix = $real->ix;
          nice "[GV $tix]";
          B::Assembler::maxsvix($tix) if $debug{A};
          asm "gv_copyx", $realix;
          $svtab{$$gv} = $varix = $ix = $tix++;
          asm "sv_flags",  $gv->FLAGS, as_hex( $gv->FLAGS );
          asm "xmg_stash", $stashix if $stashix;
          asm "sv_refcnt", $gv->REFCNT;
          return $ix;
        }
        $copy_stashix = $gv->STASH->ix
          if $gv->FLAGS & 0x01000000 and ( !$real or $$real != $$gv );    # SVf_FAKE
      }
      nice $late ? "[GV $ix of the main pad]" : "[GV $tix]";
      B::Assembler::maxsvix($tix) if $debug{A};
      # The tied %!, %+ and %- are made by the fetch of their glob as hash,
      # which loads Errno or Tie::Hash::NamedCapture. Saved as they are
      # their class was not loaded: $!{ENOENT} was false.
      my $tiedhash = ($PERL510 and $name =~ /^main::[!+-]\z/ and ${ $gv->HV }) ? 1 : 0;
      if ($copy_stashix) {
        asm "newpv", pvstring $gv->NAME;
        asm "gv_newx", $copy_stashix;
        $desired = 1;    # with its own slots
      }
      elsif ($tiedhash) {
        asm "newpv", pvstring $name;
        asm "gv_fetchpvn_flags", ( 1 << 7 ) | B::SVt_PVHV();    # GV_ADD
      } elsif ($late) {
        asm "ldsv", $varix = $ix unless $ix == $varix;
      } else {
        asm_gv_fetch($name);
      }
      asm "stsv", $tix if $PERL56;
      $svtab{$$gv} = $varix = $ix = $tix++ unless $late;
      asm "sv_flags",  $gv->FLAGS, as_hex($gv->FLAGS);
      asm "xmg_stash", $stashix if $stashix;
      asm "sv_refcnt", $gv->REFCNT;
      asm "xgv_flags", $gv->GvFLAGS, as_hex($gv->GvFLAGS);

      asm "gp_refcnt", $gv->GvREFCNT;
      asm "load_glob", $ix if $name eq "CORE::GLOBAL::glob";
      # sub utf8::valid :lvalue :method; The attributes of a declaration
      # for an XSUB, which is not saved: perl or its module makes it again,
      # without.
      if ( $PERL510 and !$gv->CVGEN ) {
        my $xsub = $gv->CV;
        my $attrs = ( $$xsub and $xsub->can('XSUB') and $xsub->XSUB and !$xsub->CONST )
          ? $xsub->CvFLAGS & ( B::CVf_LVALUE() | B::CVf_METHOD() ) : 0;
        asm "gp_cv_attrs", $attrs if $attrs;
      }
      # *alias = *glob; with the sub of a file which is required again at
      # load-time. That sub is not saved, the alias would have none:
      # share the GP of the glob, which gets it, as BEGIN { *is = *main::is }
      if ($PERL510 and $gv->can('EGV')) {
        my $egv = $gv->EGV;
        my $cv  = $gv->CV;
        if ( $$egv and $$egv != $$gv and ref($egv) eq 'B::GV' and $egv->isGV_with_GP
          and $egv->GP == $gv->GP
          and $$cv and $cv->can('FILE') and !defined $files{ $cv->FILE } )
        {
          my $egvix = $egv->ix;
          nice1 "-GP of *" . $egv->STASH->NAME . "::" . $egv->NAME . "-";
          asm "ldsv", $varix = $ix unless $ix == $varix;
          asm "gp_share", $egvix;
          return $ix;
        }
      }
      return $ix
        unless $desired || desired $gv;
      # the magical $1, $&, $$, $0, $! ... are created by gv_fetchpvx, and
      # $^N, $^W, ${^PREMATCH}, ${^GLOBAL_PHASE} and the like: as saved
      # scalars they were undef, or the value of compile-time
      $svix = $name =~ /^main::(?:\d+|[^\w\@:]|\cPREMATCH|\cMATCH|\cPOSTMATCH
                                 |\cGLOBAL_PHASE|\cCHILD_ERROR_NATIVE|\cLAST_FH|\cTAINT
                                 |\cLAST_SUCCESSFUL_PATTERN|\cMAX_NESTED_EVAL_BEGIN_BLOCKS
                                 |\cUNICODE|\cUTF8LOCALE|\cUTF8CACHE|\cSAFE_LOCALES
                                 |\cENCODING|\cE_NCODING|\cOPEN|\cWARNING_BITS)\z/x
        ? 0 : $gv->SV->ix;
      $svix = $gv->SV->ix if $name eq "main::\cL" and $] < 5.018;    # formfeed
      my $av = $gv->AV;
      # the magical @+, @- and @{^CAPTURE} are created by gv_fetchpvx
      $avix = ($$av and $av->MAGICAL and grep { $_->TYPE eq 'D' } $av->MAGIC)
        ? 0 : $av->ix;
      # A saved @ISA is not assigned: its class is entered into PL_isarev
      # of its parents at the end, see isa_changed
      push @isa_avs, $avix
        if $PERL510 and $avix and $gv->NAME eq 'ISA' and $av->FILL >= 0;
      $hvix = $tiedhash ? 0 : $gv->HV->ix;

      # XXX {{{{
      my $cv = $gv->CV;
      # With a CVGEN the glob is the method cache of its class, for a method
      # of a parent class. It is not valid in another process: without
      # its sub, which may not be saved, it said there is no such method.
      # Can't locate object method "import" via package "less::again"
      my $cvcache = $gv->CVGEN ? 1 : 0;
      # a freed CV is a B::NULL
      $cvix = !$cvcache && $$cv && $cv->can('FILE') && defined $files{ $cv->FILE } ? $cv->ix : 0;
      # my sub f { } BEGIN { *alias = \&f } The sub in the pad is empty, in
      # no file, until introcv gives it the body of its prototype: the
      # glob has the same one.
      $cvix = $cv->ix
        if !$cvcache and !$cvix and $$cv and $cv->can('CvFLAGS') and $PERL522
        and $cv->CvFLAGS & 0x10000 and !$cv->XSUB and !${ $cv->ROOT }; # CVf_LEXICAL
      # *alias = \&XS::sub; The CV is only a stub with the GV of the XSUB,
      # which pp_entersub calls, when its module is loaded.
      # And *myabs = \&CORE::abs; a core sub which gv.c makes with the glob
      # in CORE, saved with its ops.
      if ( !$cvcache and !$cvix and $$cv and $cv->can('XSUB') and !$cv->CONST
           and ( $cv->XSUB or $cv->FILE eq 'gv.c' ) ) {
        my $cvgv = $cv->GV;
        my $orig = eval { $cvgv->STASH->NAME . "::" . $cvgv->NAME };
        $cvix = $cv->ix if defined $orig and $orig ne $name and $orig !~ /^__ANON__::/
          and ( $cv->XSUB or $orig =~ /^CORE::\w+\z/ );
      }
      my $form = $gv->FORM;
      $formix = $$form && $form->can('FILE') && defined $files{ $form->FILE } ? $form->ix : 0;

      $ioix = $name !~ /STDOUT$/ ? $gv->IO->ix : 0;

      # }}}} XXX

      nice1 "-GP-", asm "ldsv", $varix = $ix, sv_flags($gv) unless $ix == $varix;
      asm "gp_sv", $svix, sv_flags( $gv->SV ) if $svix;
      asm "gp_av", $avix, sv_flags( $gv->AV ) if $avix;
      asm "gp_hv", $hvix, sv_flags( $gv->HV ) if $hvix;
      asm "gp_cv", $cvix, sv_flags( $gv->CV ) if $cvix;
      asm "gp_io", $ioix if $ioix;
      asm "gp_form",  $formix if $formix;
      # none after undef *glob
      my $gvfile = $gv->FILE;
      asm "gp_file",  pvix $gvfile if defined $gvfile and length $gvfile;
      asm "gp_line",  $gv->LINE if $gv->LINE;
      asm "formfeed", $svix if $name eq "main::\cL" and $] < 5.018;
    }
    else {
      nice "[GV $tix]";
      B::Assembler::maxsvix($tix) if $debug{A};
      asm "newsvx", $gv->FLAGS, $debug{Comment} ? sv_flags($gv) : '';
      asm "stsv", $tix if $PERL56;
      $svtab{$$gv} = $varix = $ix = $tix++;
      if ( !$PERL510 ) {
        asm "xgv_flags", $gv->GvFLAGS;  # GV_without_GP has no GvFlags
      }
      if ( !$PERL510 and !$PERL56 and $gv->STASH ) {
        my $stashix = $gv->STASH->ix;
        asm "xgv_stash", $stashix;
      }
      if ($PERL510 and $gv->FLAGS & 0x40000000) { # SVpbm_VALID
        my $bm = bless $gv, "B::BM";
        $bm->bsave($ix); # also saves magic
      } elsif (ref $gv eq "B::PVLV") { # isa B::GV: \substr, \pos, \vec
        $gv->bsave($ix);
      } else {
        $gv->B::PVMG::bsave($ix);
      }
    }
    $ix;
  }
}

# The keys of a restricted hash which are allowed, but not there, as of
# lock_keys(%h, @keys): placeholders, which B does not show. Stored with
# the placeholder as value, the special SV after the ones of B, the loader
# counts them in the magic of the hash. Without them, but with this magic,
# keys %h was -1 and a list of it Out of memory.
my $placeholder_ix;
sub hv_hidden_keys {
  my $hv = shift;
  return unless $PERL510 and $hv->MAGICAL and grep { $_->TYPE eq '%' and $_->LENGTH > 0 } $hv->MAGIC;
  local ( $@, $! );
  return unless defined &Hash::Util::hidden_ref_keys
    or eval { require Hash::Util; defined &Hash::Util::hidden_ref_keys };
  return Hash::Util::hidden_ref_keys( $hv->object_2svref );
}

sub placeholder_ix {
  $placeholder_ix ||= do {
    nice "[SPECIAL $tix]";
    asm "ldspecsvx", scalar(@specialsv_name), '&PL_sv_placeholder';
    $varix = $tix++;
  };
}

sub B::HV::ix {
  my $hv = shift;
  my $ix = $svtab{$$hv};
  defined($ix) ? $ix : do {
    my ( $ix, $i, @array );
    my $name = $hv->NAME;
    my $flags = $hv->FLAGS & ~SVf_READONLY;
    $flags &= ~SVf_PROTECT if $PERL522;
    if ($name) {
      nice "[STASH $tix]";
      B::Assembler::maxsvix($tix) if $debug{A};
      if ( $PERL510 and no_strconst($name) ) {
        asm "newpv", pvstring $name;
        asm "gv_stashpvn";
      }
      else {
        asm "gv_stashpvx", cstring $name;
      }
      asm "ldsv", $tix if $PERL56;
      asm "sv_flags", $flags, as_hex($flags);
      $svtab{$$hv} = $varix = $ix = $tix++;
      # a pvindex is a C string: gv_stashpvn has set the name with a NUL
      asm "xhv_name", pvix $name unless $PERL510 and no_strconst($name);

      # my $pmrootix = $hv->PMROOT->ix;	# XXX
      asm "ldsv", $varix = $ix unless $ix == $varix;
      # asm "xhv_pmroot", $pmrootix;	# XXX
      $hv->save_class($ix) if $hv->can('FIELDS_buf');
    }
    else {
      nice "[HV $tix]";
      B::Assembler::maxsvix($tix) if $debug{A};
      # sv_magic sets the magic flags. With them hv_store would call the set
      # magic of an empty chain, or the one of %^H for the HV of hintseval.
      $flags &= ~0x02e00000 if $PERL510;    # nor SVf_OOK: no aux struct yet
      asm "newsvx", $flags, $debug{Comment} ? sv_flags($hv) : '';
      asm "stsv", $tix if $PERL56;
      $svtab{$$hv} = $varix = $ix = $tix++;
      my $stash = $hv->SvSTASH;
      my $stashix = $stash ? $hv->SvSTASH->ix : 0;
      for ( @array = $hv->ARRAY ) {
        next if $i = not $i;
        $_ = $_->ix;
      }
      my @hidden = hv_hidden_keys($hv);
      push @array, map { $_, placeholder_ix() } @hidden;
      nice1 "-HV-", asm "ldsv", $varix = $ix unless $ix == $varix;
      # a key with a unicode character is written as UTF-8: hv_store_utf8
      my $utf8key;
      for (@array) {
        if ( $i = not $i ) {
          $utf8key = !$PERL56 && utf8::is_utf8($_);
          asm( "newpv", pvstring $_ );
        }
        else {
          asm( $utf8key ? "hv_store_utf8" : "hv_store", $_ );
        }
      }
      if ( VERSION < 5.009 ) {
        asm "xnv", $hv->NVX;
      }
      asm "xmg_stash", $stashix if $stashix;
      asm( "xhv_riter", $hv->RITER ) if VERSION < 5.009;
      # after the elements: tied hashes as %+ and %-
      $hv->domagic($ix) if $PERL510 and $hv->MAGICAL;
    }
    if ($name) {
      # A stash exists apart from the bytecode, with the objects of the
      # BEGIN blocks which are run again. They may be freed later: add the
      # references of the saved objects, the count would get too low.
      # S_curse: Assertion `SvTYPE(stash) == SVt_PVHV' failed, at destruct.
      asm "sv_refcnt_add", $hv->REFCNT - 1 if $hv->REFCNT > 1;
    } else {
      asm "sv_refcnt", $hv->REFCNT if $hv->REFCNT != 1;
    }
    $hv->save_p5class($ix) if $name and $hv->can('IS_CLASS') and $hv->IS_CLASS;
    if ($hv->FLAGS & SVf_READONLY) {
      if ($name) { # a closed stash, as of a cperl class: after its GVs
        push @readonly_stashes, [$ix, $hv->FLAGS];
      } else {
        # not SVf_OOK: the loaded HV has no aux struct
        my $hvflags = $hv->FLAGS & ~0x02000000;
        asm "sv_flags", $hvflags, as_hex($hvflags);
      }
    }
    $ix;
  }
}

# cperl classes: the fields with their names and default values, as used
# by Mu::new and the field ops. Not the C layout of native classes.
sub B::HV::save_class {
  my ( $hv, $ix ) = @_;
  my $auxflags = $hv->AUX_FLAGS;
  my $fields = $hv->FIELDS_buf;
  return unless defined $fields or $auxflags & 0x1e0; # HvAUXf_ROLE|HvAUXf_NATIVE
  # the C layout of a native class: repr, size, align, then per field
  # offset, size, type and the name of its repr(CPointer) class
  my @native = $hv->can('NATIVE_LAYOUT_list') ? $hv->NATIVE_LAYOUT_list : ();
  my ($repr, $nsize, $nalign) = splice @native, 0, 3;
  for (my $i = 3; $i < @native; $i += 4) {
    no strict 'refs';
    $native[$i] = B::svref_2object(\%{$native[$i].'::'})->ix if defined $native[$i];
  }
  # (padname, \default) pairs, cperl 5.32 onwards
  my @info = $hv->can('FIELDINFO_list') ? $hv->FIELDINFO_list : ();
  my @infoix;
  while (my ($pn, $ref) = splice @info, 0, 2) {
    push @infoix, [ $pn->ix, ref $ref ? B::svref_2object($ref)->ix : 0 ];
  }
  nice "-CLASS-",
    asm "ldsv", $varix = $ix unless $ix == $varix;
  asm "xhv_aux_flags", $auxflags & 0x1e0 if $auxflags & 0x1e0; # HvAUXf_ROLE|HvAUXf_NATIVE
  if ($repr) {
    my $n = @native / 4;
    asm "xhv_native_new", $n;
    asm "xhv_native_size", $nsize;
    asm "xhv_native_align", $nalign;
    # repr(CPointer) has no fields, the pointer size is in the first
    asm "xhv_native_fsize", $nsize unless $n;
    for my $i (0 .. $n - 1) {
      my ($off, $fsize, $type, $klassix) = @native[4*$i .. 4*$i+3];
      asm "xhv_native_field", $i;
      asm "xhv_native_offset", $off;
      asm "xhv_native_fsize", $fsize;
      asm "xhv_native_ftype", $type;
      asm "xhv_native_klass", $klassix if $klassix;
    }
  }
  if (defined $fields) {
    asm "newpv", pvstring $fields;
    asm "xhv_fields";
  }
  if (@infoix) {
    asm "xhv_fieldinfo_new", scalar @infoix;
    for (@infoix) {
      asm "xhv_fieldinfo_pn", $_->[0];
      asm "xhv_fieldinfo_sv", $_->[1] if $_->[1];
    }
  }
}

# The perl5 class feature, since 5.37.9: the constructor, initfields CV,
# ADJUST blocks, param map and fields of a class of the compiled files.
# Other classes are created by their require.
sub B::HV::save_p5class {
  my ( $hv, $ix ) = @_;
  my $init = $hv->CLASS_initfields_cv;
  return unless $$init and $files{ $init->FILE };
  nice "-CLASS-",
    asm "ldsv", $varix = $ix unless $ix == $varix;
  # the class with its constructor first, a BEGIN block may need it
  asm "xhv_class_new", $hv->CLASS_next_fieldix
    | ($hv->CLASS_flags & 1 ? 0x80000000 : 0); # HvCLASSf_SEALED
  my @svix = map { $$_ ? $_->ix : () } $hv->CLASS_superclass, $init,
    $hv->CLASS_adjust_blocks, $hv->CLASS_param_map;
  my ($fields) = $hv->CLASS_fields;
  my $fieldsix = $fields ? $fields->ix : 0;
  asm "ldsv", $varix = $ix unless $ix == $varix;
  asm "xhv_class_sv", $_ for @svix;
  asm "xhv_class_fields", $fieldsix if $fieldsix;
}

sub B::NULL::ix {
  my $sv = shift;
  $$sv ? $sv->B::SV::ix : 0;
}

sub B::NULL::opwalk { 0 }

#################################################

sub B::NULL::bsave {
  my ( $sv, $ix ) = @_;

  nice '-' . B::class($sv) . '-', asm "ldsv", $varix = $ix, sv_flags($sv)
    unless $ix == $varix;
  if ($PERL56) {
    asm "stsv", $ix;
  } else {
    asm "sv_refcnt", $sv->REFCNT if $sv->REFCNT != 1;
  }
}

sub B::SV::bsave;
*B::SV::bsave = *B::NULL::bsave;

sub B::RV::bsave($$) {
  my ( $sv, $ix ) = @_;
  my $rvix = $sv->RV->ix;
  $sv->B::NULL::bsave($ix);
  # RV with DEBUGGING already requires sv_flags before SvRV_set
  my $flags = $sv->FLAGS;
  # no SVpgv_GP. Not with another type: there it is SVprv_PCS_IMPORTED until
  # 5.42, the mark of the reference of an imported constant in its stash.
  $flags &= ~0x8000 if ($flags & 0xff) == $SVt_PVGV and $PERL522;
  # A weak reference is loaded as strong one, and weakened then: with the
  # backref of its referent.
  my $weak = $PERL510 && $flags & 0x80000000 && $flags & SVf_ROK;
  $flags &= ~0x80000000 if $weak;
  asm "sv_flags", $flags, as_hex($flags);
  asm "xrv", $rvix;
  asm "rv_weaken" if $weak and $rvix;
}

# A boolean: 1 if true, 2 if false, else 0. B::SV::IsBOOL and TRUE came
# with 5.38, the booleans with 5.36: there ByteLoader tells.
my $sv_bool = B::SV->can('IsBOOL') ? sub { $_[0]->IsBOOL ? ( $_[0]->TRUE ? 1 : 2 ) : 0 }
  : eval { require ByteLoader; ByteLoader->can('sv_bool') }
  ? sub { ByteLoader::sv_bool( ${ $_[0] } ) } : undef;

sub B::PV::bsave($$) {
  my ( $sv, $ix ) = @_;
  # a reference in a PV body, as a folded constant with an object: use bigint
  return $sv->B::RV::bsave($ix)
    if $PERL512 and $sv->FLAGS & B::SVf_ROK and ref $sv eq "B::PV";
  $sv->B::NULL::bsave($ix);
  return unless $sv;
  # A boolean of 5.36, the copy of !!1 or !!0 with the string of
  # PL_sv_yes or PL_sv_no. With its own string builtin::is_bool was false.
  if ( my $bool = $sv_bool ? $sv_bool->($sv) : 0 ) {
    my $flags = $sv->FLAGS;
    asm "sv_bool", $bool;    # asm skips an arg of 0
    asm "sv_flags", $flags, as_hex($flags);
    return;
  }
  if ($PERL56) {
    #$sv->B::SV::bsave;
    if ($sv->FLAGS & $POK) {
      asm  "newpv", pvstring $sv->PV;
      asm  "xpv";
    }
  } elsif ($PERL518 and (($sv->FLAGS & SVf_IsCOW) == SVf_IsCOW)) { # COW
    # B::PV::PV is empty without SVf_POK, PVBM returns SvPVX with SvCUR
    asm "newpv", pvstring(($sv->FLAGS & (B::SVf_POK|B::SVp_POK)) == B::SVp_POK
                          ? $sv->PVBM : $sv->PV);
    if ($sv->FLAGS & 0x20000000 and $sv->LEN) {    # SVf_UTF8
      # The COW buffer of a utf8 string, not a shared hash key: as hek it
      # would be downgraded if within latin1, and match \w differently,
      # as the name of use constant with a latin1 character.
      asm "xpv";
      asm "sv_flags", $sv->FLAGS & ~SVf_IsCOW, as_hex($sv->FLAGS & ~SVf_IsCOW);
    } else {
      asm "xpvshared";
    }
  } elsif ($PERL510 and (($sv->FLAGS & 0x09000000) == 0x09000000)) { # SHARED
    if ($sv->FLAGS & 0x40000000 and !($sv->FLAGS & 0x00008000)) { # pbm_VALID, !SCREAM
      asm "newpv", pvstring $sv->PVBM;
    } else {
      asm "newpv", pvstring $sv->PV;
    }
    asm "xpvshared";
  } elsif ($PERL510 and $sv->FLAGS & 0x40000000 and !($sv->FLAGS & 0x00008000)) { # pbm_VALID, !SCREAM
    asm "newpv", pvstring $sv->PVBM;
    asm "xpv";
  } else {
    asm "newpv", pvstring(($sv->FLAGS & (B::SVf_POK|B::SVp_POK)) == B::SVp_POK
                          ? $sv->PVBM : $sv->PV);
    asm "xpv";
  }
}

sub B::IV::bsave($$) {
  my ( $sv, $ix ) = @_;
  return $sv->B::RV::bsave($ix)
    if $PERL512 and $sv->FLAGS & B::SVf_ROK;
  $sv->B::NULL::bsave($ix);
  if ($PERL56) {
    asm $sv->needs64bits ? "xiv64" : "xiv32", $sv->IVX;
  } else {
    asm "xiv", $sv->IVX;
  }
}

sub B::NV::bsave($$) {
  my ( $sv, $ix ) = @_;
  $sv->B::NULL::bsave($ix);
  asm "xnv", sprintf "%.40g", $sv->NVX;
}

sub B::PVIV::bsave($$) {
  my ( $sv, $ix ) = @_;
  if ($PERL56) {
    $sv->B::PV::bsave($ix);
  } else {
    # const hash keys as PVIV with only SVp_POK, e.g. %h=(1,2)
      $sv->FLAGS & (B::SVf_POK|B::SVp_POK) ? $sv->B::PV::bsave($ix)
    : $sv->ROK ? $sv->B::RV::bsave($ix)
    :            $sv->B::NULL::bsave($ix);
  }
  if ($PERL510) { # See note below in B::PVNV::bsave
    return if $sv->isa('B::AV');
    return if $sv->isa('B::HV');
    return if $sv->isa('B::CV');
    return if $sv->isa('B::GV');
    return if $sv->isa('B::IO');
    return if $sv->isa('B::FM');
  }
  bwarn( sprintf( "PVIV sv:%s flags:0x%x", B::class($sv), $sv->FLAGS ) )
    if $debug{M};

  if ($PERL56) {
    my $iv = $sv->IVX;
    asm $sv->needs64bits ? "xiv64" : "xiv32", $iv;
  } else {
    # PVIV GV 8009, GV flags & (4000|8000) illegal (SVpgv_GP|SVp_POK)
    asm "xiv", !ITHREADS
      && (($sv->FLAGS & ($SVf_FAKE|SVf_READONLY)) == ($SVf_FAKE|SVf_READONLY))
         ? "0 # but true" : $sv->IVX;
  }
}

sub B::PVNV::bsave($$) {
  my ( $sv, $ix ) = @_;
  $sv->B::PVIV::bsave($ix);
  if ($PERL510) {
    # getting back to PVMG
    return if $sv->isa('B::AV');
    return if $sv->isa('B::HV');
    return if $sv->isa('B::CV');
    return if $sv->isa('B::FM');
    return if $sv->isa('B::GV');
    return if $sv->isa('B::IO');

    # cop_seq range instead of a double. (IV, NV)
    unless ($PERL522 or $sv->FLAGS & (SVf_NOK|SVp_NOK)) {
      asm "cop_seq_low", $sv->COP_SEQ_RANGE_LOW;
      asm "cop_seq_high", $sv->COP_SEQ_RANGE_HIGH;
      return;
    }
  }
  asm "xnv", sprintf "%.40g", $sv->NVX;
}

sub B::PVMG::domagic($$) {
  my ( $sv, $ix ) = @_;
  nice1 '-MAGICAL-'; # no empty line before
  # Not the sv magic \0, and not the regdata D of @+ and @-, whose mg_obj
  # is no SV but the name. Their GVs create them.
  # Nor the backrefs <: rv_weaken adds them for each weak reference.
  # Nor the call checker ] of a sub, a C function: an imported builtin
  # function or a cperl macro. Loaded without it a string eval with a call
  # of the sub crashed in newUNOP. So the call is checked as of any sub.
  # Nor the utf8 cache w, its offsets are no string: it was loaded with
  # the length 0 and the position -1 (panic: sv_len_utf8 cache with cperl).
  # not % of a restricted hash: the loader counts its placeholders
  # Nor U, uvar: its data are the C functions of a module, as of fieldhash
  # of Hash::Util::FieldHash, which the loaded program called (SEGV).
  my @mglist = grep { ord($_->TYPE) and $_->TYPE !~ /^[D<\]w%U]\z/ } $sv->MAGIC;
  my ( @mgix, @namix );
  for my $mg (@mglist) {
    push @mgix, $mg->OBJ->ix;
    push @namix, $mg->PTR->ix if $mg->LENGTH == B::HEf_SVKEY;
  }

  nice1 '-' . B::class($sv) . '-', asm "ldsv", $varix = $ix unless $ix == $varix;
  # sv_magic croaks on readonly SVs, e.g. the vstring of use v5.36
  my $flags = $sv->FLAGS;
  $flags &= ~0x02000000 if ref $sv eq "B::HV";    # no aux struct: not SVf_OOK
  my $ro = $flags & SVf_READONLY;
  asm "sv_flags", $flags & ~(SVf_READONLY|SVf_PROTECT), as_hex($flags) if $ro;
  for (@mglist) {
    asm "sv_magic", ord($_->TYPE), cstring $_->TYPE;
    asm "mg_obj",   shift @mgix;
    my $length = $_->LENGTH;
    if ( $_->TYPE eq 'g' and !$PERL56 ) {    # pos: the offset is its length, no name
      asm "mg_len",   $length    if $length;
      asm "mg_flags", $_->FLAGS  if $_->FLAGS;
    }
    elsif ( $_->TYPE eq 't' and !$PERL56 ) {
      # taint: its length is the tainted flag, no name. mg_name without a
      # pv set it to 0, the value of BEGIN { $p = $ENV{PATH} } was clean.
      asm "mg_len", $length if $length;
    }
    elsif ( $length == B::HEf_SVKEY and !$PERL56) {
      asm "mg_namex", shift @namix;
    }
    elsif ( $length > 0 and !$PERL56 and !defined $_->PTR ) {
      # the index of the element of a tied array (packelem), no name
      asm "mg_len", $length;
    }
    elsif ($length) {
      asm "newpv", pvstring $_->PTR;
      $PERL56
        ? asm "mg_pv"
        : asm "mg_name";
    }
  }
  asm "sv_flags", $flags, as_hex($flags) if $ro;
}

sub B::PVMG::bsave($$) {
  my ( $sv, $ix ) = @_;
  my $stashix = $sv->SvSTASH->ix;
  $sv->B::PVNV::bsave($ix);
  asm "xmg_stash", $stashix if $stashix;
  # XXX added SV->MAGICAL to 5.6 for compat
  $sv->domagic($ix) if $PERL56 ? MAGICAL56($sv) : $sv->MAGICAL;
}

# An object of a perl5 class, with its fields. It has no PV, IV and NV.
sub B::OBJ::bsave($$) {
  my ( $sv, $ix ) = @_;
  my @fields = map { $$_ ? $_->ix : 0 } $sv->FIELDS;
  my $stashix = $sv->SvSTASH->ix;
  $sv->B::NULL::bsave($ix);
  asm "xmg_stash", $stashix;
  $sv->domagic($ix) if $sv->MAGICAL;
  return unless @fields;
  asm "ldsv", $varix = $ix unless $ix == $varix;
  asm "xobj_new", scalar @fields;
  asm "xobj_field", $_ for @fields;
}

# What the BEGIN blocks changed in the process, not in the data of the
# program: the environment, the umask and the selected handle, compared
# with the state when the compiler was loaded. Returns a sub which does it
# again, to run when the program is loaded, after its BEGIN blocks which
# are run again.
my %begin_env   = %ENV;
my $begin_umask = umask;

sub begin_state_sub {
  my $out = shift;    # the selected handle, its name or a reference to the glob
  my ( %set, @del );
  for my $k ( keys %ENV ) {
    my ( $old, $new ) = ( $begin_env{$k}, $ENV{$k} );
    next if exists $begin_env{$k} and !defined $old and !defined $new;
    $set{$k} = $new
      unless exists $begin_env{$k} and defined $old and defined $new and $old eq $new;
  }
  @del = grep { !exists $ENV{$_} } keys %begin_env;
  my $umask = umask;
  undef $umask if defined $umask and defined $begin_umask and $umask == $begin_umask;
  undef $out if defined $out and !ref $out and $out eq 'main::STDOUT';
  return unless %set or @del or defined $umask or defined $out;
  package main;
  no strict;
  no warnings;
  return sub {
    delete @ENV{@del} if @del;
    $ENV{$_} = $set{$_} for keys %set;
    umask $umask if defined $umask;
    select $out if defined $out;
  };
}

# The compile-time side of ByteLoader.xs sees what the regex compiler did:
# the results of a charnames handler and the origin of the code blocks.
# The hooks for the charnames are of 5.28, the code blocks of 5.22.
my $bl_hooks = eval { require ByteLoader; ByteLoader->can('compile_hooks') } ? 1 : 0;
my $bl_code_blocks = ByteLoader->can('re_code_blocks') ? 1 : 0;
ByteLoader::compile_hooks(1) if $bl_hooks;

# A \N{name} left in a pattern, as with m'\N{name}', was resolved by the
# regex compiler with the charnames handler of %^H. Returns the pattern
# with the results as the lexer writes them, \N{U+41.42}, for a PMOP or a
# REGEXP of B. The handler is not called again at load-time: it may have a
# state, and its module may not be loaded there.
sub charnames_resolved {
  my ( $pv, $addr, $is_op ) = @_;
  return unless $bl_hooks;
  my %res = ByteLoader::re_charnames( $addr, $is_op ) or return;
  my $ok = 1;
  $pv =~ s{\\(?:N\{([^\}]*)\}|.)}{
    my ( $all, $name ) = ( $&, $1 );
    if ( !defined $name or $name =~ /^U\+/ ) { $all }
    elsif ( !exists $res{$name} ) { $ok = 0; $all }
    elsif ( !length $res{$name} ) { '\\N{_}' }
    else { '\\N{U+' . join( '.', map { sprintf "%X", ord } split //, $res{$name} ) . '}' }
  }gse;
  return $ok ? $pv : undef;
}

# A qr object with code blocks, (?{ }) and (??{ }), made at compile-time:
# their ops are in the list of the QR op in its anon sub, the closure with
# the lexicals of the blocks. Returns the sub, the list and the text for
# each op of the list: the constants there can be objects of
# overload::constant, not to be concatenated again.
sub regexp_code_info {
  my $rx = shift;
  return unless $bl_code_blocks and $rx->can('qr_anoncv');
  my $cv = $rx->qr_anoncv;
  return unless $cv and $$cv and ref($cv) eq 'B::CV' and ${ $cv->ROOT };
  my $inner = $cv->ROOT->first;
  $inner = $inner->sibling
    while $$inner and $inner->name ne 'qr' and ${ $inner->sibling };
  return unless $$inner and $inner->name eq 'qr';
  my $list = $inner->code_list;
  return unless $list and $$list and $list->can('first');
  my @cb = ByteLoader::re_code_blocks( $$rx, 0 ) or return;
  my $pv = $rx->precomp;
  return unless defined $pv;
  my $utf8 = utf8::is_utf8($pv);
  utf8::encode($pv) if $utf8;
  # A block is a null op and the constant with its text, which starts where
  # the text so far ends. The first constant before it has the text between.
  my ( @text, $block );
  my $pos = 0;
  for ( my $kid = $list->first->sibling; $$kid; $kid = $kid->sibling ) {
    my $name = $kid->name;
    if ( $name eq 'null' and $kid->flags & B::OPf_SPECIAL() ) {
      return if $block or !@cb;
      $block = [ splice @cb, 0, 3 ];
      return if defined $block->[2] or $block->[0] != $pos;    # of another qr
    }
    elsif ( $name eq 'const' ) {
      my $end = $block ? $block->[1] + 1 : @cb ? $cb[0] : length $pv;
      return if $end < $pos or $end > length $pv;
      push @text, substr( $pv, $pos, $end - $pos );
      $pos = $end;
      undef $block;
    }
    else {
      return;
    }
  }
  return if $block or @cb or !@text or $pos != length $pv;
  if ($utf8) { utf8::decode($_) for @text }
  return ( $cv, $list, \@text );
}

# A qr object made at compile-time, BEGIN { $re = qr/x/i }. It is compiled
# again by the loader, the body of a REGEXP is nothing to store.
my ( %regexp_flags, @regexp_keep );
sub B::REGEXP::bsave($$) {
  my ( $sv, $ix ) = @_;
  return $sv->B::PVMG::bsave($ix) unless $PERL522 and $sv->can('compflags');
  my $stashix = $sv->SvSTASH->ix;
  # bit 31, not used by the RXf_PMf flags: an utf8 pattern
  my $compflags = exists $regexp_flags{$$sv} ? $regexp_flags{$$sv} : $sv->compflags;
  my $flags = $compflags & 0x3fffffff;
  $flags |= 0x80000000 if $sv->FLAGS & B::SVf_UTF8();
  my $pv = $sv->precomp;
  my ( $cv, $list, $text ) = regexp_code_info($sv);
  my ( $listix, $textix, $src );
  if ($cv) {
    # the closure and the texts. Kept: its address is its index
    unshift @$text, $cv->object_2svref;
    push @regexp_keep, $text;
    ( $listix, $textix ) = ( $list->ix, B::svref_2object($text)->ix );
    # bit 30: use re 'eval', PREGf_USE_RE_EVAL
    $flags |= 0x40000000 if $sv->can('INTFLAGS') and $sv->INTFLAGS & 0x20;
  }
  elsif ( defined $pv and $pv =~ /\\N\{(?!U\+)/ ) {
    my $resolved = charnames_resolved( $pv, $$sv, 0 );
    ( $src, $pv ) = ( $pv, $resolved ) if defined $resolved;
  }
  $sv->B::NULL::bsave($ix);
  asm "ldsv", $varix = $ix unless $ix == $varix;
  # the stash before the compile, which may die
  asm "xmg_stash", $stashix if $stashix;
  if ($cv) {
    asm "pregcomp_arg", $textix;
    asm "pregcomp_expr", $listix;
  }
  if ( defined $src ) {
    asm "newpv", pvstring $src;
    asm "pregcomp_src";
  }
  asm "newpv", pvstring $pv;
  asm "pregcomp_sv", $flags;
  $sv->domagic($ix) if $sv->MAGICAL;
}

sub B::PVLV::bsave($$) {
  my ( $sv, $ix ) = @_;
  my $type = $sv->TYPE;
  # The element of a tied hash or array: with T its target is a HE, which
  # is not stored. As t the target is the LV itself, as sv_dup does it.
  my $tied = ( $type eq "t" or $type eq "T" );
  my $targix = 0;
  unless ($tied) {
    my $targ = $sv->TARG;
    $targix = $targ->ix if $$targ and ref $targ ne "B::SPECIAL";
  }
  $sv->B::PVMG::bsave($ix);
  asm "ldsv", $varix = $ix unless $ix == $varix;
  $targix = $ix if $tied;
  asm "xlv_targ",    $targix if $targix and !$PERL56;
  asm "xlv_targoff", $sv->TARGOFF;
  asm "xlv_targlen", $sv->TARGLEN;
  # as number: the assembler took the bare char as 0
  asm "xlv_type",    ord( $tied ? "t" : $type );
}

sub B::BM::bsave($$) {
  my ( $sv, $ix ) = @_;
  $sv->B::PVMG::bsave($ix);
  asm "xpv_cur",      $sv->CUR if $] > 5.008;
  asm "xbm_useful",   $sv->USEFUL;
  asm "xbm_previous", $sv->PREVIOUS;
  asm "xbm_rare",     $sv->RARE;
}

# True for an in-memory handle. Via a glob: PerlIO::get_layers of cperl
# 5.32 returns nothing for the reference to an IO.
sub io_is_scalar {
  my $o = shift;
  local *B::Bytecode::IO_TMP;
  *B::Bytecode::IO_TMP = $o;
  return scalar grep { $_ eq 'scalar' } PerlIO::get_layers(*B::Bytecode::IO_TMP);
}

my @io_text;
sub B::IO::bsave($$) {
  my ( $io, $ix ) = @_;
  my $topix    = $io->TOP_GV->ix;
  my $fmtix    = $io->FMT_GV->ix;
  my $bottomix = $io->BOTTOM_GV->ix;
  # not the method: the handle may be blessed into any class
  my $o  = $PERL56 ? undef : $io->object_2svref();
  # A tied handle, BEGIN { tie *FH, "T" }: fileno would call its FILENO
  # method, which it may not have. The PerlIO below it is not asked.
  my $tied = ( !$PERL56 and $io->MAGICAL and grep { $_->TYPE eq 'q' } $io->MAGIC ) ? 1 : 0;
  my $fd = ( $PERL56 or $tied ) ? undef : fileno($o);
  # An in-memory handle to read from, BEGIN { open $fh, '<', \$text }, is
  # opened again on the rest of its text. The variable is not known.
  my $textix;
  if ( $PERL510 and defined $fd and $fd == -1 and $io->IoTYPE eq '<' and io_is_scalar($o) ) {
    my $pos  = tell($o);
    my $rest = do { local $/; readline($o) };
    seek( $o, $pos, 0 );
    $rest = '' unless defined $rest;
    push @io_text, \( my $rv = \$rest );    # kept: the index is cached by address
    $textix = B::svref_2object( $io_text[-1] )->ix;
  }
  $io->B::PVMG::bsave($ix);
  asm "xio_lines",       $io->LINES;
  asm "xio_page",        $io->PAGE;
  asm "xio_page_len",    $io->PAGE_LEN;
  asm "xio_lines_left",  $io->LINES_LEFT;
  asm "xio_top_name",    pvix $io->TOP_NAME;
  asm "xio_top_gv",      $topix;
  asm "xio_fmt_name",    pvix $io->FMT_NAME;
  asm "xio_fmt_gv",      $fmtix;
  asm "xio_bottom_name", pvix $io->BOTTOM_NAME;
  asm "xio_bottom_gv",   $bottomix;
  asm "xio_subprocess",  $io->SUBPROCESS unless $PERL510;
  asm "xio_type",        ord $io->IoTYPE;
  if ($PERL56) { # do not mess with PerlIO
    asm "xio_flags",       $io->IoFLAGS;
  } else {
    # XXX IOf_NOLINE off was added with 5.8, but not used (?)
    # IoFLAGS is a number since 5.10: its ord was 48 for 0, IOf_UNTAINT, and
    # 51 for 32, with IOf_ARGV: the handle was closed at eof.
    my $ioflags = $io->IoFLAGS;
    $ioflags = ord $ioflags unless $PERL510;
    asm "xio_flags", $ioflags & ~32;			# XXX IOf_NOLINE 32
  }
  # issue93: restore std handles
  if ($textix) {
    asm "xio_scalar", $textix;
  }
  elsif (!$PERL56) {
    bwarn( "io ix=$ix perlio no fileno for ".ref($o) ) if defined $fd and $fd < 0;
    my $i = 0;
    foreach (qw(stdin stdout stderr)) {
      # A handle without fd is taken as stdout. But not one to read from:
      # a readline from it set the error flag of STDOUT, and the next
      # print of an integer stopped after it.
      if ($io->IsSTD($_) or (defined $fd and $fd == -$i and !($i and $io->IoTYPE eq '<'))) {
	nice1 "-perlio_$_($fd)-";
	# bwarn( "io $ix perlio_$_($fd)" );
	asm "xio_flags",  $io->IoFLAGS;
	asm "xio_ifp",    $i;
      }
      $i++;
    }
  }
}

# A BEGIN block which is run again at load-time found every sub of the
# program defined, which it references. When it ran at compile-time the
# ones after it were not yet: BEGIN { require './test.pl'; undef
# &Regexp::DESTROY } removed the sub Regexp::DESTROY of the program
# (re/qr_gc.t). Such a sub is loaded before the block as it was, a stub,
# and with its body after the block ran. The same CV, the block may have
# taken a reference to it: use overload '+' => \&add;
my ( $begin_cv, @begin_stubs, %begin_fill );

sub begin_stub {
  my $cv = shift;
  return 0 unless ref($cv) eq 'B::CV' and $$cv != $$begin_cv and !$cv->XSUB;
  return 0 if $begin_fill{$$cv};
  # not an anon sub, a closure, a lexical sub or another block
  return 0 if $cv->CvFLAGS & 0x101e0 or !${ $cv->ROOT };
  # of its file, not of one which the block requires and which is compiled
  # with it, as test.pl by -H
  return 0 unless $cv->FILE eq $begin_cv->FILE and $files{ $cv->FILE };
  return 0 unless $cv->OUTSIDE_SEQ > $begin_cv->OUTSIDE_SEQ;
  # nor a sub of the block
  for ( my $out = $cv->OUTSIDE ; ref($out) eq 'B::CV' and $$out ; $out = $out->OUTSIDE ) {
    return 0 if $$out == $$begin_cv;
  }
  return 1;
}

# Saves a BEGIN block to run again, and returns its index.
sub begin_ix {
  my $outer = $begin_cv;
  $begin_cv = shift;
  my $ix = $begin_cv->ix;
  $begin_cv = $outer;
  return $ix;
}

# The bodies of the subs defined after the block, when it is run.
# With a pattern only the ones with such a name, now: a pattern with
# \p{IsMine} calls its sub when it is loaded.
sub begin_stubs_fill {
  my $re = shift;
  my @later;
  while ( my $stub = shift @begin_stubs ) {
    my ( $cv, $ix ) = @$stub;
    if ($re) {
      my $name = $] >= 5.018001 ? $cv->NAME_HEK : undef;
      $name = $cv->GV->NAME if !defined $name and ref( $cv->GV ) eq 'B::GV';
      push( @later, $stub ), next unless defined $name and $name =~ $re;
    }
    local $begin_fill{$$cv} = 1;
    asm "ldsv", $varix = $ix unless $ix == $varix;
    asm "sv_flags", $cv->FLAGS, as_hex( $cv->FLAGS );
    $cv->bsave($ix);
  }
  push @begin_stubs, @later;
}

my @op_roots;    # the roots of the subs, for op_parent

sub B::CV::bsave($$) {
  my ( $cv, $ix ) = @_;
  $B::Bytecode::curcv = $cv;
  my $stashix   = $cv->STASH->ix;
  # A named CV (lexsub, or a sub referenced by its stash since 5.22) has
  # no GV. B::CV::GV would create it and upgrade the stash entry.
  my $name_hek  = $] >= 5.018001 ? $cv->NAME_HEK : undef;
  my $gvix      = (!defined $name_hek and $cv->GV and ref($cv->GV) ne 'B::SPECIAL')
    ? $cv->GV->ix : 0;
  if ( $begin_cv and $PERL522 and begin_stub($cv) ) {
    push @begin_stubs, [ $cv, $ix ];
    asm "ldsv", $varix = $ix unless $ix == $varix;
    # no prototype yet, nor blessed
    asm "sv_flags", $cv->FLAGS & 0xff, as_hex( $cv->FLAGS & 0xff );
    asm "xcv_stash", $stashix if $stashix;
    if ($gvix) {
      asm "xcv_gv", $gvix;
    } elsif ( defined $name_hek ) {
      asm "xcv_name_hek", pvix $name_hek;
    }
    return;
  }
  my $padlistix = $cv->PADLIST->ix;
  my $outsideix = $cv->OUTSIDE->ix;
  # cperl extern sub: ROOT is its C function CvXFFI, START its ffi_cif.
  # Without the signature op as body.
  my $ffi = ($Config{usecperl} and $cv->CvFLAGS & 0x800000) ? 1 : 0; # CVf_EXTERN
  my ($startix, $rootix, $sigopix) = (0, 0, 0);
  if ($ffi) {
    B::C::ffi_sigop_unlink($cv) if defined &B::C::ffi_sigop_unlink;
    my $sigop = $cv->SIGOP;
    $sigopix = $sigop->ix if $sigop and $$sigop;
  } else {
    # there's no main_cv->START optree since 5.18
    # Without a root START is not an op: the slab of a sub being compiled,
    # or of the freed CV of a required file, the outside of its subs.
    push @op_roots, $cv->ROOT unless $B::OP::does_parent;    # for op_parent
    $startix = $cv->START->opwalk
      if $$cv == ${main_cv()} ? $] < 5.018 : ${$cv->ROOT};
    $rootix  = $cv->ROOT->ix;
    # cperl: the signature op of a sub with signature, an op of its body.
    # prototype(\&sub) is made from it, and the multi dispatch decodes the
    # param types of the candidates from it [cperl #456]
    if ($Config{usecperl} and $cv->CvFLAGS & 0x40000 and $cv->can('SIGOP')) { # CVf_HASSIG
      my $sigop = $cv->SIGOP;
      $sigopix = $sigop->ix if $sigop and $$sigop and $rootix;
    }
  }
  # cperl: the pristine optree of an inlinable sub, its leavesub with the
  # start op as next. cv_undef disables the cvcheck guards of the inlined
  # calls only with it: undef &name; was ignored by them (lib/inline.t 49,
  # 50). And an eval at run-time inlines its calls as in perl.
  my $inlineix = 0;
  if ($Config{usecperl} and $rootix and $cv->CvFLAGS & 0x400000 # CVf_INLINABLE
      and defined &B::C::cv_inline_swap) {
    if (B::C::cv_inline_swap($cv)) {
      my $inline = $cv->ROOT;
      $inline->next->opwalk if ${$inline->next};
      $inlineix = $inline->ix;
    }
    B::C::cv_inline_swap($cv);
  }
  # TODO 5.14 will need CvGV_set to add backref magic
  # Only a constant XSUB has its value there. The prototype of a constant
  # closure, sub () { $x }, is CvCONST with its START in this union.
  my $xsubanyix  = ($cv->CONST and !$PERL56 and $cv->XSUB) ? $cv->XSUBANY->ix : 0;
  my $muarg = mu_accessor($cv, $name_hek);

  $cv->B::PVMG::bsave($ix);
  asm "xcv_stash",       $stashix if $stashix;
  asm "xcv_start",       $startix if $startix; # e.g. main_cv 5.18
  asm "xcv_root",        $rootix if $rootix;
  asm "xcv_xsubany",     $xsubanyix if !$PERL56 and $xsubanyix;
  asm "xcv_padlist",     $padlistix;
  asm "xcv_sigop",       $sigopix if $sigopix;
  asm "xcv_inline",      $inlineix if $inlineix;
  asm "xcv_mu_xsub",     $muarg if defined $muarg;
  asm "xcv_outside",     $outsideix if $outsideix;
  asm "xcv_outside_seq", $cv->OUTSIDE_SEQ if !$PERL56 and $cv->OUTSIDE_SEQ;
  asm "xcv_depth",       $cv->DEPTH if $cv->DEPTH;
  # add the RC flag if there's no backref magic. eg END (48)
  my $cvflags = $cv->CvFLAGS;
  # Not for named CVs without GV: cvgv_set() asserts !CvCVGV_RC
  # Nor for the sub of its glob: that reference is weak, a backref of the
  # glob which the ByteLoader adds. With the flag the glob was freed twice.
  my $gvcv = $gvix ? $cv->GV->CV : undef;
  # and the format of its glob
  $gvcv = $cv->GV->FORM if $gvix and ref($cv) eq 'B::FM';
  if ($gvcv and $$gvcv == $$cv and $] >= 5.017) {
    $cvflags &= ~0x400;
  } else {
    $cvflags |= 0x400 if $] >= 5.013 and !$cv->MAGIC and $gvix;
  }
  # cperl: the proto of multi subs or method combinations is an XSUB with
  # its candidates in XSUBANY. Saved as stub, CVf_MULTI without CVf_ISXSUB,
  # the first call rebuilds it from the stash: multi_rebuild [cperl #16]
  if ($Config{usecperl} and ($cvflags & 0x1000008) == 0x1000008 and !$cv->CONST) {
    $cvflags &= ~0x8;
    push @multi_protos, $ix;
  }
  asm "xcv_flags",       $cvflags;
  if ( $begin_fill{$$cv} ) {
    # the stub has its glob or name: a second backref of the glob to it
    # failed an assertion of sv_kill_backrefs
  } elsif ($gvix) {
    asm "xcv_gv",        $gvix;
  } elsif (defined $name_hek) { # ignore main_cv
    asm "xcv_name_hek",  pvix $name_hek;   # set name_hek for lexsub (#130)
  #} elsif ($] >= 5.017004) {                   # 5.18.0 empty name, missing B API
  #  asm "xcv_name_hek",  pvix "_";
  }
  asm "xcv_file",        pvix $cv->FILE if $cv->FILE;    # XXX AD
  # cperl: the call checker of a macro runs it. A C function, its magic ]
  # is not saved: a string eval called the macro as a sub (comp/macro.t)
  if ($Config{usecperl} and $cvflags & 0x10000000    # CVf_MACRO
      and grep { $_->TYPE eq ']' } $cv->MAGIC) {
    asm "newpv", pvstring '&' . (defined $name_hek ? $name_hek : $cv->GV->NAME);
    asm "xcv_macro";
  }
  bsave_extern($cv) if $ffi;
}

# A cperl class field accessor is the XSUB Mu_sv_xsub or Mu_av_xsub with
# the field index in XSUBANY. Returns the arg of xcv_mu_xsub, the index
# shifted left with bit 0 for an array or hash field.
sub mu_accessor {
  my ($cv, $name_hek) = @_;
  return unless $Config{usecperl} and !defined $name_hek and $cv->XSUB and !$cv->CONST;
  my $gv = $cv->GV;
  return unless ref $gv eq 'B::GV';
  my $stash = $gv->STASH;
  return unless ref $stash eq 'B::HV' and $stash->can('FIELDS_buf')
    and $stash->can('FIELDINFO_list');
  my $fields = $stash->FIELDS_buf;
  return unless defined $fields and length $fields;
  # the pad size byte, then "name\0" with the pad offset bytes
  my $padsize = ord substr($fields, 0, 1);
  my ($p, @names) = (1);
  while ($p < length($fields) and substr($fields, $p, 1) ne "\0") {
    my $end = index($fields, "\0", $p);
    push @names, substr($fields, $p, $end - $p);
    $p = $end + 1 + $padsize;
  }
  my $ix = $cv->XSUBANY;
  return unless defined $names[$ix] and $names[$ix] eq $gv->NAME;
  my $pn = ($stash->FIELDINFO_list)[2 * $ix];
  my $array = ($pn and $$pn and substr($pn->PVX, 0, 1) =~ /^[@%]/) ? 1 : 0;
  return $ix << 1 | $array;
}

# cperl extern sub: the C symbol is found again by the name of its
# compile-time address, else by its name, as the name of an IFUNC
# implementation may not be found. Without (miniperl) it stays null.
sub bsave_extern {
  my $cv = shift;
  my $xffi = $cv->XFFI;
  return unless $xffi and $$xffi;
  my ($addrname, $lib) = defined &B::C::ffi_dladdr ? B::C::ffi_dladdr($$xffi) : ();
  # :symbol(NAME) is kept in the prototype slot, without SVf_POK
  my $name = ($cv->CUR and defined $cv->PVX) ? $cv->PVX
    : $cv->NAME_HEK // ($cv->GV and ref($cv->GV) ne 'B::SPECIAL' ? $cv->GV->NAME : '');
  $name =~ s/^.*:://;
  # in libc, libperl or perl itself: found as is
  undef $lib if defined $lib and ($lib =~ /\blibperl\b|\blibc\.so/
    or (require Cwd and (Cwd::realpath($lib) || $lib) eq Cwd::realpath($^X)));
  asm "xcv_ffi_lib", pvix $lib if defined $lib;
  asm "xcv_ffi_symbol", pvix $addrname if defined $addrname;
  asm "xcv_ffi_symbol", pvix $name if length $name and ($addrname // '') ne $name;
}

sub B::FM::bsave($$) {
  my ( $form, $ix ) = @_;

  $form->B::CV::bsave($ix);
  asm "xfm_lines", $form->LINES;
}

# an AV or padl_sym
sub B::PAD::bsave($$) {
  my ( $av, $ix ) = @_;
  my @array = $av->ARRAY;
  # save the elements
  if ( ITHREADS and $PERL522 ) {
    my $late = $begin_main_pad && $$av == $begin_main_pad;
    for my $sv (@array) {
      # The sub of a gv op, not of the compiled files: its glob by name,
      # which the file of the sub fills, as the op has it without threads.
      # The sub was saved with its body, the one of the compile-time: with
      # the "(eval 4)" of the BEGIN block which is run again as (eval 1).
      if ( my $cv = pad_stash_entry_cv($sv) ) {
        $sv = !$files{ $cv->FILE } ? extern_cv_gvix($sv) : $late ? rv_late_ix($sv) : $sv->ix;
      } else {
        $sv = ( $late and ref($sv) eq 'B::GV' ) ? gv_late_ix($sv) : $sv->ix;
      }
    }
  } else {
    $_ = $_->ix for @array;
  }
  $av->B::NULL::bsave($ix);
  my $fill = scalar @array;
  asm "av_extend", $fill if @array;
  # Also the single empty slot 0 of a sub without lexicals: cv_clone_pad
  # truncates the pad of a clone to the fill of the pad of its proto,
  # and frees its @_.
  asm "av_pushx", $_ for @array;
}

sub B::AV::bsave {
  my ( $av, $ix ) = @_;
  if (ref $av eq 'B::AV' and $av->can('NATIVE') and my $type = $av->NATIVE) {
    # cperl #14: my int @a. Loaded as a plain real array with the boxed
    # values, which av_native converts to the raw values and frees, and
    # adds the native magic. Shaped arrays keep their size.
    # The boxed elements are temporary SVs, freed with their objects.
    # Keep them, the ix cache is by address.
    my @array = $av->ARRAY;
    push @B::Bytecode::native_elems, @array;
    @array = map { $_->ix } @array;
    my $flags = $av->FLAGS;
    my %ntype = (int => 0x1000, num => 0x2000, uint => 0x4000); # SVpav_NATIVE_*
    nice "-AV-",
      asm "ldsv", $varix = $ix, sv_flags($av) unless $ix == $varix;
    # without SVpav_NATIVE, SVpav_SHAPED, SVs_RMG|GMG|SMG, with SVpav_REAL
    my $plain = ($flags & ~0x20e07000) | 0x40000000;
    asm "sv_flags", $plain, as_hex($plain);
    asm "av_extend", $#array if @array;
    asm "av_pushx", $_ for @array;
    asm "av_native", $ntype{$type};
    asm "sv_flags", $flags, as_hex($flags);
    asm "sv_refcnt", $av->REFCNT if $av->REFCNT != 1;
    my $stashix = $av->SvSTASH->ix;
    asm "xmg_stash", $stashix if $stashix;
    return;
  }
  if (!$PERL56 and $av->MAGICAL) {
    $av->B::PVMG::bsave($ix);
    for ($av->MAGIC) {
      return if $_->TYPE eq 'P'; # 'P' tied AV has no ARRAY/FETCHSIZE,..., test 16
      # but e.g. 'I' (@ISA) has
    }
  }
  my @array = $av->ARRAY;
  $_ = $_->ix for @array; # hack. walks the ->ix methods to save the elements
  my $stashix = $av->SvSTASH->ix;
  nice "-AV-",
    asm "ldsv", $varix = $ix, sv_flags($av) unless $ix == $varix;

  if ($PERL56) {
    # SvREADONLY_off($av) w PADCONST
    asm "sv_flags", $av->FLAGS & ~SVf_READONLY, as_hex($av->FLAGS);
    $av->domagic($ix) if MAGICAL56($av);
    asm "xav_flags", $av->AvFLAGS, as_hex($av->AvFLAGS);
    asm "xav_max", -1;
    asm "xav_fill", -1;
    if ($av->FILL > -1) {
      asm "av_push", $_ for @array;
    } else {
      asm "av_extend", $av->MAX if $av->MAX >= 0 and $av->{ref} ne 'PAD';
    }
    asm "sv_flags", $av->FLAGS if $av->FLAGS & SVf_READONLY; # restore flags
  } else {
    #$av->domagic($ix) if $av->MAGICAL; # XXX need tests for magic arrays
    asm "av_extend", $av->MAX if $av->MAX >= 0;
    asm "av_pushx", $_ for @array;
    if ( !$PERL510 ) {        # VERSION < 5.009
      asm "xav_flags", $av->AvFLAGS, as_hex($av->AvFLAGS);
    }
    # asm "xav_alloc", $av->AvALLOC if $] > 5.013002; # XXX new but not needed
  }
  asm "sv_refcnt", $av->REFCNT if $av->REFCNT != 1;
  asm "xmg_stash", $stashix if $stashix;
}

# since 5.18
sub B::PADLIST::bsave {
  my ( $padl, $ix ) = @_;
  my @array = $padl->ARRAY;
  my $max = scalar @array;
  bless $array[0], 'B::PADNAMELIST' if ref $array[0] eq 'B::AV';
  bless $array[1], 'B::PAD' if ref $array[1] eq 'B::AV';
  my $pnl = $array[0]->ix; # padnamelist
  my $pad = $array[1]->ix; # pad syms
  nice "-PADLIST-",
    asm "ldsv", $varix = $ix unless $ix == $varix;
  asm "padl_name", $pnl;
  asm "padl_sym",  $pad;
  if ($PERL522) {
    asm "padl_id",    $padl->id if $padl->id;
    # 5.18-20 has no PADLIST->outid API, uses xcv_outside instead
    asm "padl_outid", $padl->outid if $padl->outid;
  }
}

# since 5.22
sub B::PADNAME::bsave {
  my ( $pn, $ix ) = @_;
  my $stashix = $pn->OURSTASH->ix;
  my $typeix = $pn->TYPE->ix;
  # a field of a perl5 class: fieldix, fieldstash, paramname, def flags
  my @field = $pn->can('FIELDINFO') ? $pn->FIELDINFO : ();
  my @fieldix = map { $$_ ? $_->ix : () } @field ? @field[1,2] : ();
  nice "-PADNAME-",
    asm "ldsv", $varix = $ix unless $ix == $varix;
  # the name is already set by newpadnx
  my $flags = $pn->FLAGS;
  asm "padn_stash", $stashix if $stashix;
  asm "padn_type", $typeix if $typeix;
  asm "padn_flags", $flags & 0xff if $flags & 0xff; # turn of SVf_FAKE, U8 only
  asm "padn_seq_low", $pn->COP_SEQ_RANGE_LOW;
  asm "padn_seq_high", $pn->COP_SEQ_RANGE_HIGH;
  asm "padn_refcnt", $pn->REFCNT if $pn->REFCNT != 1;
  #asm "padn_len", $pn->LEN if $pn->LEN;
  if (@field) {
    asm "padn_fieldinfo", $field[0] | $field[3] << 30;
    asm "padn_field_sv", $_ for @fieldix;
  }
}

# since 5.22
sub B::PADNAMELIST::bsave {
  my ( $padnl, $ix ) = @_;
  my @array = $padnl->ARRAY;
  $_ = $_->ix for @array;
  nice "-PADNAMELIST-",
    asm "ldsv", $varix = $ix unless $ix == $varix;
  asm "padnl_push", $_ for @array;
  # for pad_findmy in string evals
  asm "padnl_maxnamed", $padnl->MAXNAMED if $padnl->MAXNAMED;
  asm "padnl_refcnt", $padnl->REFCNT if $padnl->REFCNT != 1;
}

sub B::GV::desired {
  my $gv = shift;
  my ( $cv, $form );
  if ( $debug{Gall} and !$PERL510 ) {
    select *STDERR;
    eval "require B::Debug;";
    $gv->debug;
    select *STDOUT;
  }
  # no file after undef *glob, or for a stub
  no warnings 'uninitialized';
  $files{ $gv->FILE } && $gv->LINE
    || ${ $cv   = $gv->CV }   && $files{ $cv->FILE }
    || ${ $form = $gv->FORM } && $files{ $form->FILE }
    || program_glob($gv)
    || tied_handle($gv);
}

# True for an XSUB under another name than the one of its glob.
sub xsub_alias {
  my ( $cv, $name ) = @_;
  return 0 unless $PERL510 and $$cv and $cv->can('XSUB') and $cv->XSUB and !$cv->CONST;
  my $cvgv = $cv->GV;
  my $orig = eval { $cvgv->STASH->NAME . "::" . $cvgv->NAME };
  return ( defined $orig and $orig ne $name and $orig !~ /^__ANON__::/ ) ? 1 : 0;
}

# BEGIN { tie *STDIN, "Class" }: the glob is one of perl, not of a file of
# the program, but its handle has the tie of it.
sub tied_handle {
  my $gv = shift;
  return 0 unless $PERL510 and $gv->isGV_with_GP;
  my $io = $gv->IO;
  return ( $$io and $io->MAGICAL and grep { $_->TYPE eq 'q' } $io->MAGIC ) ? 1 : 0;
}

# use vars qw($x @y); the glob is made by vars.pm, not in a file of the
# program. But in a package of it, with the values of a BEGIN block.
# Or by a string eval: BEGIN { eval 'class C :isa(A) {' } class C :isa(B) { }
# made @C::ISA in the eval, which fails. The class had no @ISA when loaded:
# Cannot invoke a method of "B" on an instance of "C" (class/gh22169.t).
sub program_glob {
  my $gv = shift;
  return 0 unless $gv->FILE =~ m{(?:^|/)vars\.pm\z|^\(eval \d+\)\z};
  my $stash = $gv->STASH;
  return 0 unless ref($stash) eq 'B::HV' and $stash->NAME;
  # Not the alias of another glob, which a module made by an eval and
  # makes again when it is loaded, as *main::ORS = *\ of English: with
  # its slots saved $\ was a plain scalar (lib/English.t).
  if ( $gv->can('EGV') ) {
    my $egv = $gv->EGV;
    return 0 if $$egv and $$egv != $$gv;
  }
  ( my $file = $stash->NAME . ".pm" ) =~ s{::}{/}g;
  return $INC{$file} ? 0 : 1;
}

# True for a glob copy: with SVf_FAKE, or another glob than the one of its
# name, with the same GP.
sub gv_is_copy {
  my $gv = shift;
  return 1 if $gv->FLAGS & 0x01000000;
  return 0 unless $gv->isGV_with_GP and ref( $gv->STASH ) eq 'B::HV';
  my $real = gv_named($gv);
  return ( $real and $$real != $$gv and $real->isGV_with_GP and $real->GP == $gv->GP ) ? 1 : 0;
}

sub B::HV::bwalk {
  my $hv = shift;
  return if $walked{$$hv}++;
  my %stash = $hv->ARRAY;
  #while ( my ( $k, $v ) = each %stash )
  foreach my $k (keys %stash) {
    my $v = $stash{$k};
    # $main::{Q} = *STDOUT; or $main::{x} = *Foo::x; a glob copy as stash
    # entry, not the glob of its name: stored by its key. Fetched by its
    # name the entry was gone.
    if ( $PERL522 and $v->SvTYPE == $SVt_PVGV and $k !~ /::\z/
         and !( $] > 5.013005 and $hv->NAME eq 'B' ) and gv_is_copy($v) ) {
      nice "[stash entry $k]";
      my $vix = $v->ix;
      my $hvix = $hv->ix;
      asm "ldsv", $varix = $hvix unless $hvix == $varix;
      asm "newpv", pvstring $k;
      asm utf8::is_utf8($k) ? "hv_store_utf8" : "hv_store", $vix;
      next;
    }
    if ( !$PERL56 and $v->SvTYPE == $SVt_PVGV ) { # XXX ref $v eq 'B::GV'
      my $hash = $v->HV if $v->can("HV");
      if ( $hash and $$hash && $hash->NAME ) {
        $hash->bwalk;
      }
      # B since 5.13.6 (744aaba0598) pollutes our namespace. Keep it clean
      # XXX This fails if our source really needs any B constant
      unless ($] > 5.013005 and $hv->NAME eq 'B') {
	$v->ix(1) if $v->can("desired") and desired $v;
      }
    }
    else {
      if ($] > 5.013005 and $hv->NAME eq 'B') { # see above. omit B prototypes
	return;
      }
      if ($PERL522) {
        # Not a GV: a sub declaration, prototype, or since 5.22 a
        # reference to a sub or constant. Store it as is, not as GV.
        # As with the GVs only the subs of the compiled files, and the
        # constants of packages not loaded from a file.
        if ($v->FLAGS & SVf_ROK) {
          my $rv = $v->RV;
          if ($rv->isa('B::CV')) {
            # or BEGIN { $main::{u} = \&List::Util::max }, the XSUB of
            # another glob: a stub with this glob, as for *u = \&XS::sub
            next unless $files{ $rv->FILE }
              or xsub_alias( $rv, $hv->NAME . "::" . $k );
          } else {
            (my $file = $hv->NAME . ".pm") =~ s{::}{/}g;
            next if $INC{$file} and !$includeall;
          }
        }
        nice "[stash entry $k]";
        my $vix = $v->ix;
        my $hvix = $hv->ix;
        asm "ldsv", $varix = $hvix unless $hvix == $varix;
        asm "newpv", pvstring $k;
        asm utf8::is_utf8($k) ? "hv_store_utf8" : "hv_store", $vix;
        next;
      }
      nice "[prototype $tix]";
      B::Assembler::maxsvix($tix) if $debug{A};
      asm_gv_fetch( $hv->NAME . "::" . $k );
      $svtab{$$v} = $varix = $tix;
      # we need the sv_flags before, esp. for DEBUGGING asserts
      asm "sv_flags",  $v->FLAGS, as_hex($v->FLAGS);
      $v->bsave( $tix++ );
    }
  }
}

######################################################

my $op_custom = B::opnumber('custom');
# cperl: the type of the value of an op with the origin of it: declared,
# inferred or a hint, as of a multihint guard
my $op_rettype = B::OP->can('rettype') ? 1 : 0;

sub B::OP::bsave_thin {
  my ( $op, $ix ) = @_;
  bwarn( B::peekop($op), ", ix: $ix" ) if $debug{o};
  my $next   = $op->next;
  my $nextix = $optab{$$next};
  $nextix = 0, push @cloop, $op unless defined $nextix;
  if ( $ix != $opix ) {
    nice '-' . $op->name . '-', asm "ldop", $opix = $ix;
  }
  asm "op_flags",   $op->flags, op_flags( $op->flags ) if $op->flags;
  asm "op_next",    $nextix;
  # a custom op of an XS module, as of Devel::Peek::Dump: its pp function is
  # found by its name. Without: panic: unimplemented op custom
  asm "op_custom", cstring $op->name if $op->type == $op_custom and $op_custom > 0;
  # the targ of a nulled op is its former type: checked for ex-leave and
  # ex-scope of a regex code block, and for the names in warnings
  asm "op_targ",    $op->targ if $op->targ;
  asm "op_private", $op->private if $op->private;          # private concise flags?
  asm "op_rettype", $op->rettype if $op_rettype and $op->rettype;
  if ($] >= 5.017 and $op->can('slabbed')) {
    # The ops are allocated by ByteLoader, which sets op_slabbed, from the
    # slab of the compiling CV or not. op_savefree and op_static are
    # also only for the compiler.
    if ($] < 5.021) {
      asm "op_slabbed", $op->slabbed if $op->slabbed;
      asm "op_savefree", $op->savefree if $op->savefree;
      asm "op_static", $op->static if $op->static;
    }
    if ($] >= 5.019002 and $op->can('folded')) {
      asm "op_folded", $op->folded if $op->folded;
    }
    if ($] >= 5.021002 and $] < 5.021011 and $op->can('lastsib')) {
      asm "op_lastsib", $op->lastsib if $op->lastsib;
    }
    elsif ($] >= 5.021011 and $op->can('moresib')) {
      asm "op_moresib", $op->moresib if $op->moresib;
    }
  }
}

sub B::OP::bsave;
*B::OP::bsave = *B::OP::bsave_thin;

sub B::UNOP::bsave {
  my ( $op, $ix ) = @_;
  my $name    = $op->name;
  my $flags   = $op->flags;
  my $first   = $op->first;
  my $firstix = $name =~ /fl[io]p/

    # that's just neat
    || ( !ITHREADS && $name eq 'regcomp' )

    # trick for /$a/o in pp_regcomp
    || $name eq 'rv2sv'
    && $op->flags & OPf_MOD
    && $op->private & OPpLVAL_INTRO

    # change #18774 (localref) made my life hard (commit 82d039840b913b4)
    ? $first->ix
    : 0;

  # XXX Are there more new UNOP's with first?
  $firstix = $first->ix if $name eq 'require'; #issue 97
  $op->B::OP::bsave($ix);
  asm "op_first", $firstix;
}

sub B::UNOP_AUX::bsave {
  my ( $op, $ix ) = @_;
  my $name    = $op->name;
  my $flags   = $op->flags;
  my $first   = $op->first;
  my $firstix = $first->ix;
  # cperl #438: the items with the SV and GV pointers and strings, see
  # aux_items in C.xs
  my ($mode, @items) = $op->aux_items;
  my @svix = map { (ref $_ and ref $_ ne 'ARRAY') ? $_->ix : undef } @items;
  $op->B::OP::bsave($ix);
  asm "op_first", $firstix;
  if ($mode < 0) {
    die "Unsupported UNOP_AUX op $name\n";
  }
  elsif ($mode == 4) { # methstart without fields
    return;
  }
  elsif ($mode == 2) { # argelem
    asm "unop_aux_ptr", $items[0];
    return;
  }
  asm "unop_aux_new", scalar(@items) | ($mode == 1 ? 0x80000000 : 0),
    $debug{Comment} ? sprintf("%d items%s", scalar(@items), $mode == 1 ? ' +len' : '') : '';
  for my $i (0 .. $#items) {
    my $item = $items[$i];
    if (defined $svix[$i]) {
      asm "unop_aux_sv", $svix[$i];
    }
    elsif (ref $item) {
      if (defined $item->[0]) {
        asm "newpv", pvstring $item->[0];
        asm "unop_aux_pv", 0;
      } else {
        asm "unop_aux_pv", $item->[1];
      }
    }
    else {
      asm "unop_aux_iv", $item;
    }
  }
  asm "unop_aux_multiparam" if $mode == 3; # 5.44 signatures
}

sub B::METHOP::bsave($$) {
  my ( $op, $ix ) = @_;
  my $name    = $op->name;
  my $firstix = $name eq 'method' ? $op->first->ix : $op->meth_sv->ix;
  # threaded the pad offset
  my $rclass  = ITHREADS ? $op->rclass : $op->rclass->ix;
  $op->B::OP::bsave($ix);
  if ($op->name eq 'method') {
    asm "op_first", $firstix;
  } else {
    asm "methop_methsv", $firstix;
  }
  asm "methop_rclass", $rclass if $rclass or ITHREADS; # padoffset 0 valid threaded
}

sub B::BINOP::bsave($$) {
  my ( $op, $ix ) = @_;
  if ( $op->name eq 'aassign' && $op->private & B::OPpASSIGN_HASH() ) {
    my $last   = $op->last;
    my $lastix = do {
      local *B::OP::bsave   = *B::OP::bsave_fat;
      local *B::UNOP::bsave = *B::UNOP::bsave_fat;
      #local *B::BINOP::bsave = *B::BINOP::bsave_fat;
      $last->ix;
    };
    asm "ldop", $lastix unless $lastix == $opix;
    asm "op_targ", $last->targ;
    $op->B::OP::bsave($ix);
    asm "op_last", $lastix;
  }
  else {
    $op->B::OP::bsave($ix);
  }
}

# not needed if no pseudohashes

*B::BINOP::bsave = *B::OP::bsave if $PERL510;    #VERSION >= 5.009;

# deal with sort / formline

sub B::LISTOP::bsave($$) {
  my ( $op, $ix ) = @_;
  bwarn( B::peekop($op), ", ix: $ix" ) if $debug{o};
  my $name = $op->name;
  sub blocksort() { OPf_SPECIAL | OPf_STACKED }
  if ( $fat_ops and $PERL522 ) {
    # the full tree, with op_first and op_last
    require AnyDBM_File if $name eq 'dbmopen';
    $op->B::BINOP::bsave($ix);
  }
  elsif ( $name eq 'sort' && ( $op->flags & blocksort ) == blocksort ) {
    # Note: 5.21.2 PERL_OP_PARENT support work in progress
    my $first    = $op->first;
    my $pushmark = $first->sibling; # XXX may be B::NULL
    my $rvgv     = $pushmark->first;
    my $leave    = $rvgv->first;

    my $leaveix = $leave->ix;
    #asm "comment", "leave" unless $quiet;

    my $rvgvix = $rvgv->ix;
    asm "ldop", $rvgvix unless $rvgvix == $opix;
    #asm "comment", "rvgv" unless $quiet;
    asm "op_first", $leaveix;

    my $pushmarkix = $pushmark->ix;
    asm "ldop", $pushmarkix unless $pushmarkix == $opix;
    #asm "comment", "pushmark" unless $quiet;
    asm "op_first", $rvgvix;

    my $firstix = $first->ix;
    asm "ldop", $firstix unless $firstix == $opix;
    #asm "comment", "first" unless $quiet;
    asm "op_sibling", $pushmarkix if $first->has_sibling;

    $op->B::OP::bsave($ix);
    asm "op_first", $firstix;
  }
  elsif ( $name eq 'formline' ) {
    $op->B::UNOP::bsave_fat($ix);
  }
  elsif ( $name eq 'dbmopen' ) {
    require AnyDBM_File;
    $op->B::OP::bsave($ix);
  }
  else {
    $op->B::OP::bsave($ix);
  }
}

# fat versions

# or parent since 5.22
sub B::OP::has_sibling($) {
  my $op = shift;
  return $op->moresib if $op->can('moresib'); #5.22
  return $op->lastsib if $op->can('lastsib'); #5.21
  return 1;
}

sub B::OP::bsave_fat($$) {
  my ( $op, $ix ) = @_;

  if ($op->has_sibling) {
    my $sibling = $op->sibling; # might be B::NULL with 5.22 and PERL_OP_PARENT
    my $siblix = $sibling->ix;
    $op->B::OP::bsave_thin($ix);
    asm "op_sibling", $siblix;
  } elsif ($] > 5.021011 and ref($op->parent) ne 'B::NULL') {
    my $parent = $op->parent;
    my $pix = $parent->ix;
    $op->B::OP::bsave_thin($ix);
    asm "op_sibling", $pix; # but renamed to op_sibparent
  } else {
    $op->B::OP::bsave_thin($ix);
  }
  # asm "op_seq", -1;			XXX don't allocate OPs piece by piece
}

sub B::UNOP::bsave_fat {
  my ( $op, $ix ) = @_;
  my $firstix = $op->first->ix;

  $op->B::OP::bsave($ix);
  asm "op_first", $firstix;
}

sub B::BINOP::bsave_fat {
  my ( $op, $ix ) = @_;
  my $last   = $op->last;
  my $lastix = $op->last->ix;
  bwarn( B::peekop($op), ", ix: $ix $last: $last, lastix: $lastix" )
    if $debug{o};
  if ( !$PERL510 && $op->name eq 'aassign' && $last->name eq 'null' ) {
    asm "ldop", $lastix unless $lastix == $opix;
    asm "op_targ", $last->targ;
  }

  $op->B::UNOP::bsave($ix);
  asm "op_last", $lastix;
}

sub B::LOGOP::bsave {
  my ( $op, $ix ) = @_;
  my $otherix = $op->other->ix;
  bwarn( B::peekop($op), ", ix: $ix" ) if $debug{o};

  $op->B::UNOP::bsave($ix);
  asm "op_other", $otherix;
}

sub B::PMOP::bsave {
  my ( $op, $ix ) = @_;
  my ( $rrop, $rrarg, $rstart, $oncestash );

  # my $pmnextix = $op->pmnext->ix;	# XXX
  bwarn( B::peekop($op), " ix: $ix" ) if $debug{M} or $debug{o};
  # Literal code blocks, (?{ }) and (??{ }): the pattern is compiled with
  # their ops, as perl does it, not again from its string. So they see
  # the lexicals and the package of their statement, and such a qr can
  # be interpolated. The ops are saved first, here the current op changes.
  my ( $codeix, $anoncvix, $re_eval );
  # A run-time pattern with literal code blocks, /$sep(?{ $c++ })/: compiled
  # by its regcomp op with these ops. Without: Eval-group not allowed at
  # runtime, use re 'eval'
  my $rtcodeix;
  if ( $] >= 5.018 and $op->can('code_list') and !defined $op->precomp ) {
    my $code_list = $op->code_list;
    $rtcodeix = $code_list->ix if $code_list and $$code_list;
  }
  # the cop with the charnames handler for a \N{name} left in the pattern
  my ( $late_cop, $pkgix, $cn_pv );
  if ( $PERL510 ) {
    my $pv = $op->precomp;
    if ( defined $pv and $pv =~ /\\N\{(?!U\+)/ ) {
      # as the regex compiler resolved them, else with the handler at load-time
      $cn_pv = charnames_resolved( $pv, $$op, 1 );
      $late_cop = charnames_cop($op) unless defined $cn_pv;
    }
    # A user-defined property \p{IsMine} is a sub of the package of the
    # pattern, taken from PL_curstash when it is compiled: main at load-time.
    if ( $] >= 5.014 and defined $pv and $pv =~ /\\[pP]\{/ ) {
      begin_stubs_fill(qr/^I[ns]/) if @begin_stubs;
      my $cop = op_cop($op);
      my $pkg = $cop ? $cop->stashpv : undef;
      no strict 'refs';
      $pkgix = B::svref_2object( \%{ $pkg . '::' } )->ix
        if defined $pkg and length $pkg and $pkg ne 'main';
    }
  }
  my $qrix;
  if ( $] >= 5.018 and $op->can('code_list') and defined $op->precomp
       and defined &B::RXf_EVAL_SEEN and $op->reflags & B::RXf_EVAL_SEEN() )
  {
    my $code_list = $op->code_list;
    # The blocks of a qr object: the regex compiler parsed the pattern
    # again, in an eval in the scope of the pattern, since a concat overload
    # of its constants changed the text. The object is compiled with the
    # flags of the op, and the pattern from it.
    my @cb = $bl_code_blocks ? ByteLoader::re_code_blocks( $$op, 1 ) : ();
    if ( @cb and defined $cb[2] ) {
      my $qr = B::svref_2object( $cb[2] );
      my $same = 1;
      for ( my $i = 2; $i < @cb; $i += 3 ) {
        $same = 0 unless defined $cb[$i] and ${ B::svref_2object( $cb[$i] ) } == $$qr;
      }
      my $rx = $op->can('pmregexp') ? $op->pmregexp : undef;
      if (  $same and $rx and $$rx and $rx->can('compflags')
        and $qr->isa('B::REGEXP') and $qr->precomp eq $op->precomp
        and regexp_code_info($qr) )
      {
        $regexp_flags{$$qr} = $rx->compflags;
        $qrix = $qr->ix;
        $codeix = 0;
      }
    }
    if ( defined $qrix ) {
    }
    elsif ( $code_list and $$code_list ) {
      $codeix = $code_list->ix;
    }
    elsif ( $op->name eq 'qr' and $op->can('pmregexp') ) {
      # the QR op with them in the anon sub of the qr, its closure
      my $rx = $op->pmregexp;
      my $cv = ( $rx and $$rx and $rx->can('qr_anoncv') ) ? $rx->qr_anoncv : undef;
      if ( $cv and $$cv and ref($cv) eq 'B::CV' and ${ $cv->ROOT } ) {
        my $inner = $cv->ROOT->first;
        $inner = $inner->sibling
          while $$inner and $inner->name ne 'qr' and ${ $inner->sibling };
        if ( $$inner and $inner->name eq 'qr' and ${ $inner->code_list } ) {
          $anoncvix = $cv->ix;
          $codeix   = $inner->code_list->ix;
        }
      }
    }
    if ( defined $codeix ) {
      my $rx = $op->can('pmregexp') ? $op->pmregexp : undef;
      $re_eval = 1    # PREGf_USE_RE_EVAL
        if $rx and $$rx and $rx->can('INTFLAGS') and $rx->INTFLAGS & 0x20;
    }
  }
  if (ITHREADS) {
    if ( $op->name eq 'subst' ) {
      $rrop   = "op_pmreplroot";
      $rrarg  = $op->pmreplroot->ix;
      $rstart = $op->pmreplstart->ix;
    }
    elsif ( $op->name eq 'pushre' ) {
      $rrarg = $op->pmreplroot;
      $rrop  = "op_pmreplrootpo";
    }
    elsif ( $op->name eq 'split' and $] >= 5.025006 ) { # the target pad offset
      $rrarg = $op->pmreplroot;
      $rrop  = "op_pmtargetoff";
    }
    $op->B::BINOP::bsave($ix);
    if ( !$PERL56 and $op->pmstashpv )
    {    # avoid empty stash? if (table) pre-compiled else re-compile
      if ( !$PERL510 ) {
        asm "op_pmstashpv", pvix $op->pmstashpv;
      }
      else {
        # Only of a match-once pattern, m?pat?: set after its flags, as
        # PmopSTASH_set asserts PMf_ONCE.
        if ( $op->pmflags & B::PMf_ONCE() ) {
          $oncestash = $op->pmstashpv;
        } else {
          bwarn("op_pmstashpv ignored") if $debug{M};
        }
      }
    }
    elsif ($PERL56) { # ignored
      ;
    }
    else {
      bwarn("op_pmstashpv main") if $debug{M};
      asm "op_pmstashpv", pvix "main" unless $PERL510;
    }
  } # ithreads
  else {
    my $root = $op->pmreplroot;
    if ( !ref $root ) { # split into a lexical array since 5.26: the pad offset
      $rrop  = "op_pmtargetoff";
      $rrarg = $root;
    } else {
      $rrop  = "op_pmreplrootgv";
      $rrarg  = $root->ix;
    }
    $rstart = $op->pmreplstart->ix if $op->name eq 'subst';
    # 5.6 walks down the pmreplrootgv here
    # $op->pmreplroot->save($rrarg) unless $op->name eq 'pushre';
    my $stashix = $op->pmstash->ix unless $PERL56;
    $op->B::BINOP::bsave($ix);
    asm "op_pmstash", $stashix unless $PERL56;
  }

  asm $rrop, $rrarg if $rrop;
  asm "op_pmreplstart", $rstart if $rstart;

  if ( !$PERL510 ) {
    bwarn( "PMOP op_pmflags: ", $op->pmflags ) if $debug{M};
    asm "op_pmflags",     $op->pmflags;
    asm "op_pmpermflags", $op->pmpermflags;
    asm "op_pmdynflags",  $op->pmdynflags unless $PERL56;
    # asm "op_pmnext", $pmnextix;	# XXX broken
    # Special sequence: This is the arg for the next pregcomp
    asm "newpv", pvstring $op->precomp;
    asm "pregcomp";
  }
  elsif ($PERL510) {
    # Since PMf_BASE_SHIFT we need a U32, which is a new bytecode for
    # backwards compat
    asm "op_pmflags", $op->pmflags;
    asm "op_pmstashpv", pvix $oncestash if defined $oncestash;
    bwarn("PMOP op_pmflags: ", $op->pmflags) if $debug{M};
    my $pv = $op->precomp;
    if ( defined $codeix ) {
      # without a pattern: only the slot of the regexp
      asm "newpv", pvstring undef;
      asm "pregcomp";
      if ( defined $qrix ) {
        asm "pregcomp_arg", $qrix;
        # not 0: the assembler skips it
        asm $re_eval ? "pregcomp_code_eval" : "pregcomp_code", $ix;
        return;
      }
      asm "op_code_list", $codeix unless defined $anoncvix;
      asm $re_eval ? "pregcomp_code_eval" : "pregcomp_code", $codeix;
      asm "re_qr_anoncv", $anoncvix if defined $anoncvix;
      return;
    }
    asm "op_code_list", $rtcodeix if $rtcodeix;
    if ($late_cop) {
      # until late_regcomp a pattern which never matches
      asm "newpv", pvstring "(?!)";
      asm "pregcomp";
      push @late_regcomp, [ $ix, $late_cop, $pv, $op->reflags, $pkgix ];
      return;
    }
    asm "pregcomp_stash", $pkgix if $pkgix;
    if ( defined $cn_pv ) {
      asm "newpv", pvstring $pv;
      asm "pregcomp_src";
      $pv = $cn_pv;
    }
    asm "newpv", pvstring $pv;
    asm( ( defined $pv and utf8::is_utf8($pv) ) ? "pregcomp_utf8" : "pregcomp" );
    # pregcomp does not set the extflags correctly, just the pmflags
    asm "op_reflags", $op->reflags if $pv; # so overwrite the extflags
  }
}

# The parent of an op. Perl 5.22 and 5.24 have it only if built with
# PERL_OP_PARENT, else B::OP::parent returns a B::NULL: there the ops of the
# trees saved so far know it, of the main program and of the subs.
my ( %op_parent, %op_mapped );
sub op_parent {
  my $op = shift;
  return $op->parent if $B::OP::does_parent;
  for my $root ( main_root, splice @op_roots ) {
    next if !$$root or $op_mapped{$$root}++;
    my @todo = ($root);
    while ( my $p = pop @todo ) {
      next unless $p->can('first') and $p->flags & OPf_KIDS;
      for ( my $kid = $p->first; $$kid; $kid = $kid->sibling ) {
        $op_parent{$$kid} = $p;
        push @todo, $kid;
      }
    }
  }
  return $op_parent{$$op};
}

# The cop of the statement of an op: the last one before it among its
# siblings, or among the ones of its parents.
sub op_cop {
  my $op = shift;
  while ($$op) {
    my $parent = op_parent($op);
    return unless $parent and $$parent and $parent->can('first');
    my $cop;
    for ( my $kid = $parent->first; $$kid and $$kid != $$op; $kid = $kid->sibling ) {
      $cop = $kid if $kid->isa('B::COP');
    }
    return $cop if $cop;
    $op = $parent;
  }
  return;
}

# A \N{name} left in a pattern, as with m'\N{name}', is resolved by the
# regex compiler with the charnames handler of %^H: the one of the hints
# of the cop of the pattern, if it has one.
sub charnames_cop {
  my $cop = op_cop(shift) or return;
  return unless $] >= 5.014 and $cop->can('hints_hash');
  my $rhe = $cop->hints_hash;
  return unless $rhe and $$rhe and $rhe->can('HASH');
  my $handler = $rhe->HASH->{charnames};
  return ( defined $handler and $handler =~ /^CODE\(0x[0-9a-f]+\)\z/ ) ? $cop : undef;
}

# Such a pattern is compiled after everything else is loaded: the handler
# is a sub of _charnames.pm or of another module, which the BEGIN block of
# its use loads, for a pattern in a sub after the ops of the sub.
sub late_regcomp {
  while ( my $late = shift @late_regcomp ) {
    my ( $ix, $cop, $pv, $reflags, $pkgix ) = @$late;
    my $hhix = charnames_hints($cop) || 0;
    asm "ldop", $opix = $ix unless $ix == $opix;
    asm "pregcomp_hh", $hhix;
    asm "pregcomp_stash", $pkgix if $pkgix;
    asm "newpv", pvstring $pv;
    asm( utf8::is_utf8($pv) ? "pregcomp_utf8" : "pregcomp" );
    asm "op_reflags", $reflags;
  }
}

# Returns the index of a %^H with the charnames hints of a cop. There the
# handler is only the string CODE(0x...): find the sub with this address, a
# closure is gone. The sub of a file which is not compiled is fetched by
# its name: the pattern calls the one which the program has loaded, with
# its state, not a copy.
my @charnames_keep;
sub charnames_hints {
  my $cop = shift;
  my $hints = $cop->hints_hash->HASH;
  my $handler = $hints->{charnames} or return;
  $handler =~ /^CODE\(0x([0-9a-f]+)\)\z/ or return;
  my $addr = hex $1;
  my ( $code, $codename, %seen );
  my @todo = ( '_charnames::', 'main::' );
  no strict 'refs';
PKG: while ( defined( my $pkg = shift @todo ) ) {
    next if $seen{$pkg}++;
    my $stash = \%{$pkg};
    for my $name ( keys %$stash ) {
      if ( $name =~ /::\z/ ) {
        push @todo, ( $pkg eq 'main::' ? '' : $pkg ) . $name if $name ne 'main::';
        next;
      }
      my $entry = $stash->{$name};
      my $cv = ref \$entry eq 'GLOB' ? *{$entry}{CODE} : ref $entry eq 'CODE' ? $entry : undef;
      if ( $cv and 0 + $cv == $addr ) { $code = $cv; $codename = $pkg . $name; last PKG }
    }
  }
  return unless $code;
  my $cvo = B::svref_2object($code);
  my %hh = ( charnames => ( $cvo->can('FILE') and !$files{ $cvo->FILE } ) ? $codename : $code );
  # _charnames keeps its aliases as hashes in %^H, and for the run-time
  # also stringified: only these strings are in the hints of the cop.
  my %stringified = ( charnames_name_aliases => 'charnames_stringified_names',
                      charnames_ord_aliases  => 'charnames_stringified_ords',
                      charnames_inverse_ords => 'charnames_stringified_inverse_ords' );
  for my $key ( grep { /^charnames./ } keys %$hints ) {
    my $val = $hints->{$key};
    next unless defined $val;
    if ( $val =~ /^[A-Z]+\(0x[0-9a-f]+\)\z/ ) {
      my $str = $stringified{$key} or next;
      my @kv = split /,/, defined $hints->{$str} ? $hints->{$str} : '';
      pop @kv if @kv % 2;
      $hh{$key} = {@kv};
    }
    else {
      $hh{$key} = $val;
    }
  }
  push @charnames_keep, \%hh;    # keeps its address, as its index
  return B::svref_2object( \%hh )->ix;
}

# Since 5.22 the gv op of a call holds a reference to its sub, if the stash
# has no glob for it. The sub of a file which is required again at
# load-time is not saved, as with a glob: the op gets its glob, fetched by
# name. Saved as reference the program called a copy of the sub, with its
# own closed over lexicals, and all others the one of the required file:
# the test counter of t/test.pl was not shared by ok and skip. And the
# outside of the copy is the freed CV of the file.
my (%extcvgv, %extcvgv_refs);
sub extern_cv_gvix {
  my $sv = shift;
  return unless $PERL522 and $sv->FLAGS & SVf_ROK;
  my $cv = $sv->RV;
  return unless $cv->isa('B::CV') and !$files{ $cv->FILE };
  my $name = $cv->NAME_HEK;
  my $stash = $cv->STASH;
  return unless defined $name and $$stash and $stash->can('NAME');
  my $ix = $extcvgv{$$cv};
  unless (defined $ix) {
    $name = $stash->NAME . "::" . $name;
    nice "[GV $tix of sub $name]";
    B::Assembler::maxsvix($tix) if $debug{A};
    asm_gv_fetch($name);
    $extcvgv{$$cv} = $varix = $ix = $tix++;
  }
  # one for the stash and one for each op
  asm "ldsv", $varix = $ix unless $ix == $varix;
  asm "sv_refcnt", ++$extcvgv_refs{$$cv} + 1;
  $ix;
}

sub B::SVOP::bsave {
  my ( $op, $ix ) = @_;
  my $svix = $op->name eq 'gv' && extern_cv_gvix($op->sv);
  $svix = $op->sv->ix unless defined $svix and length $svix;

  $op->B::OP::bsave($ix);
  asm "op_sv", $svix;
}

sub B::PADOP::bsave {
  my ( $op, $ix ) = @_;

  $op->B::OP::bsave($ix);

  # XXX crashed in 5.11 (where, why?)
  #if ($PERL512) {
  asm "op_padix", $op->padix;
  #}
}

sub B::PVOP::bsave {
  my ( $op, $ix ) = @_;
  $op->B::OP::bsave($ix);
  # goto ""; has an empty label, not none
  my $pv = $op->pv;
  return unless defined $pv and (length $pv or $op->name ne 'trans');

  if ( $op->name eq 'trans' ) {
    asm "op_pv_tr", join ',', length($pv) / 2, unpack( "s*", $pv );
  }
  else {
    asm "newpv", pvstring $pv;
    asm "op_pv";
  }
}

sub B::LOOP::bsave {
  my ( $op, $ix ) = @_;
  my $nextix = $op->nextop->ix;
  my $lastix = $op->lastop->ix;
  my $redoix = $op->redoop->ix;

  $op->B::BINOP::bsave($ix);
  asm "op_redoop", $redoix;
  asm "op_nextop", $nextix;
  asm "op_lastop", $lastix;
}

# The lexical warnings bitmask is a new temporary B::PV for each COP,
# maybe at the address of a previous one, and BSET_cop_warnings frees
# the SV. So save a new SV for each, not via the cached ix.
sub warnings_ix($) {
  my $warn = shift;
  return $warn->ix if !$PERL510 or $warn->isa('B::SPECIAL'); # pWARN_ALL/NONE/STD
  nice "[WARNINGS $tix]";
  B::Assembler::maxsvix($tix) if $debug{A};
  asm "newsvx", $warn->FLAGS, $debug{Comment} ? sv_flags($warn) : '';
  my $ix = $varix = $tix++;
  asm "newpv", pvstring $warn->PV;
  asm "xpv";
  $ix;
}

# The lexical hints hash of a cop, %^H at its compile-time, a chain shared
# by the cops of its scope: the values of (caller)[10], and what less,
# overloading, sort and the like look for at run-time. The first cop of
# a chain stores the pairs and keeps the chain as object, which the others
# share. The label of a cop is in its chain too, as the key ":", set by
# cop_label then.
my ( %hints_cop, @hints_keep );
sub cop_hints_hash {
  my ( $cop, $ix ) = @_;
  return unless $] >= 5.014 and $cop->can('hints_hash');
  my $rhe = $cop->hints_hash;
  return unless $rhe and $$rhe and $rhe->can('HASH');
  my $from = $hints_cop{$$rhe};
  if ( defined $from ) {
    asm "cop_hints_copy", $from;
    return;
  }
  my $h = $rhe->HASH;
  return unless $h and grep { $_ ne ':' } keys %$h;
  push @hints_keep, $h;    # the values keep their address, as their index
  for my $k ( sort keys %$h ) {
    next if $k eq ':';
    my $valix = B::svref_2object( \$h->{$k} )->ix;
    asm "newpv", pvstring $k;
    asm "cop_hints_store", $valix;
  }
  # not the cop: the one of a BEGIN block is freed with it
  nice1 "-hints hash $tix-";
  B::Assembler::maxsvix($tix) if $debug{A};
  asm "cop_hints_stx";
  $hints_cop{$$rhe} = $tix++;
}

sub B::COP::bsave {
  my ( $cop, $ix ) = @_;
  my $warnix = warnings_ix $cop->warnings;
  if (ITHREADS) {
    $cop->B::OP::bsave($ix);
    asm "cop_stashpv", pvix $cop->stashpv, $cop->stashpv;
    asm "cop_file",    pvix $cop->file,    $cop->file;
  }
  else {
    my $stashix = $cop->stash->ix;
    my $fileix  = $PERL56 ? pvix($cop->file) : $cop->filegv->ix(1);
    $cop->B::OP::bsave($ix);
    asm "cop_stash",  $stashix;
    asm "cop_filegv", $fileix;
  }
  cop_hints_hash( $cop, $ix );
  asm "cop_label", pvix $cop->label, $cop->label if $cop->label;    # XXX AD
  asm "cop_seq", $cop->cop_seq;
  asm "cop_arybase", $cop->arybase unless $PERL510;
  asm "cop_line", $cop->line;
  asm "cop_warnings", $warnix;
  if ($PERL510) {
    # the run-time hints (strict refs, ...) and for string evals
    asm "cop_hints", $cop->hints;
    asm "cop_features", $cop->features if $cop->can('features');
  }
  if ( !$PERL510 and !$PERL56 ) {
    asm "cop_io", $cop->io->ix;
  }
}

# The ops reachable from $op in exec order, with the branches after their
# op. As B::OP::oplist, but without its op_opt check: the peephole
# optimizer of cperl leaves op_opt unset for some ops, such as padav and
# the nextstate before a loop, where B::OP::oplist stopped.
sub exec_oplist {
  my ($op, $list, $seen) = @_;
  for (; $$op; $op = $op->next) {
    last if $seen->{$$op}++;
    push @$list, $op;
    my $name = $op->name;
    if ($name eq 'subst') {
      exec_oplist($op->pmreplstart, $list, $seen);
      next;
    }
    if ($name eq 'sort') {
      if (($op->flags & (OPf_STACKED|OPf_SPECIAL)) == (OPf_STACKED|OPf_SPECIAL)) {
        # pass pushmark, rv2gv and leave
        my $kid = $op->first->sibling->first->first;
        exec_oplist($kid->next, $list, $seen);
      }
      next;
    }
    if ($op->isa('B::LOGOP')) {
      exec_oplist($op->other, $list, $seen);
    }
    elsif ($op->isa('B::LOOP')) {
      exec_oplist($op->lastop, $list, $seen);
      exec_oplist($op->nextop, $list, $seen);
      exec_oplist($op->redoop, $list, $seen);
    }
  }
  $list;
}

sub B::OP::opwalk {
  my $op = shift;
  my $ix = $optab{$$op};
  defined($ix) ? $ix : do {
    my $ix;
    my @oplist = ($PERL56 and $op->isa("B::COP"))
      ? () : @{exec_oplist($op, [], \%oplisted)}; # 5.6 may be called by a COP
    push @cloop, undef;
    $ix = $_->ix while $_ = pop @oplist;
    #print "\n# rest of cloop\n";
    while ( $_ = pop @cloop ) {
      asm "ldop",    $optab{$$_};
      asm "op_next", $optab{ ${ $_->next } };
    }
    $ix;
  }
}

# Do run-time requires with -b savebegin and without -i includeall.
# Otherwise all side-effects of BEGIN blocks are already in the current
# compiled code.
# -b or !-i will have smaller code, but run-time access of dependent modules
# such as with python, where all modules are byte-compiled.
# With -i the behaviour is similar to the C or CC compiler, where everything
# is packed into one file.
# Redo only certain ops, such as push @INC ""; unshift @INC "" (TODO *INC)
# use/require defs and boot sections are already included.

# True for a BEGIN block of the main program which is run again at
# load-time without -b: one with a require, use or eval, or with use_ok or
# plan for the tests.
sub begin_runs_again {
  my $cv = shift;
  return 0 if $includeall or !$mainfile{ $cv->FILE };
  for ( my $op = $cv->START ; $$op ; $op = $op->next ) {
    my $name = $op->name;
    return 1 if $name eq 'require' or $name eq 'entereval';
    next unless $name eq 'gv';
    my $gv = B::class($op) eq 'SVOP'
      ? $op->gv : ( ( $cv->PADLIST->ARRAY )[1]->ARRAY )[ $op->padix ];
    # since 5.22 a gv op may hold a reference to its sub instead
    return 1 if $$gv and $gv->isa("B::GV") and $gv->NAME =~ /use_ok|plan/;
  }
  return 0;
}

# A BEGIN block, also use, holds the lexicals it closes over until it is
# freed, right after it ran. Under O they are all kept, and without -b not
# saved: do not count their references. Else my $x; BEGIN { $x = ... } is
# not freed at the exit of its scope, but replaced, and a DESTROY is late.
# The same as in B::C.
# But a block which is run again is saved with its pad, and freed after
# it: with its reference not counted the lexical was freed with it, and
# my $PERLIO; BEGIN { require './test.pl'; $PERLIO = ... } was any other SV
# in the main program (io/layers.t, op/caller.t).
my %begin_refs;
sub count_begin_refs {
  return if $savebegins or $] < 5.022;
  my $begin_av = begin_av;
  return unless $begin_av->isa('B::AV');
  for my $cv ($begin_av->ARRAY) {
    next unless ref($cv) eq 'B::CV' and !$cv->XSUB;
    next if begin_runs_again($cv);
    my $padlist = $cv->PADLIST;
    next unless $$padlist and $padlist->can('ARRAYelt');
    my $names = $padlist->ARRAYelt(0);
    my $pad   = $padlist->ARRAYelt(1);
    next unless $$names and $$pad and ref($pad) eq 'B::AV';
    my @names = $names->ARRAY;
    my @pad   = $pad->ARRAY;
    # an anon sub of it keeps it as its CvOUTSIDE
    next if grep { ref($_) eq 'B::CV' } @pad;
    for my $i (1 .. $#names) {
      my $pn = $names[$i];
      next unless $$pn and $pn->can('FLAGS') and ($pn->FLAGS & 0x11) == 1; # OUTER, not our
      my $sv = $pad[$i];
      $begin_refs{$$sv}++ if $sv and $$sv and ref($sv) ne 'B::SPECIAL';
    }
  }
  return unless %begin_refs;
  my $refcnt = \&B::SV::REFCNT;
  no warnings 'redefine';
  *B::SV::REFCNT = sub {
    my $n = $refcnt->($_[0]);
    my $begin = $begin_refs{ ${ $_[0] } } or return $n;
    return $n > $begin ? $n - $begin : 1;
  };
}

# A BEGIN block is run again while the bytecode is loaded, before the
# stashes are. With use base 'Class'; or use parent -norequire, 'Class'; for
# a class of the compiled file base.pm found an empty package: "Base class
# package "Class" is empty". Save the packages named in the block before it,
# if they are not loaded from a file.
sub begin_packages {
  my $cv = shift;
  my %seen;
  local $_;    # the caller loops with it, and saving a stash changes it
  for ( my $op = $cv->START ; $$op ; $op = $op->next ) {
    next unless $op->name eq 'const';
    my $sv = B::class($op) eq 'SVOP'
      ? $op->sv : ( ( $cv->PADLIST->ARRAY )[1]->ARRAY )[ $op->targ ];
    next unless ref $sv and $$sv and $sv->can("PV") and $sv->FLAGS & B::SVf_POK();
    my $pkg = $sv->PV;
    utf8::decode($pkg) if defined $pkg and $sv->FLAGS & 0x20000000 and !utf8::is_utf8($pkg);    # SVf_UTF8
    next unless defined $pkg and $pkg =~ /^\w+(?:::\w+)*\z/ and $pkg ne 'main' and !$seen{$pkg}++;
    ( my $file = "$pkg.pm" ) =~ s{::}{/}g;
    # loaded from its file, not BEGIN { $INC{"Foo.pm"} = 1 } of a package here
    next if $INC{$file} and -f $INC{$file} and !$mainfile{ $INC{$file} };
    my $stash = \%main::;    # without creating the package
    for my $part ( split /::/, $pkg ) {
      my $glob = $stash && exists $stash->{"$part\::"} && \$stash->{"$part\::"};
      $stash = $glob && ref $glob eq 'GLOB' ? *{$glob}{HASH} : undef;
    }
    next unless $stash and grep { !/::\z/ } keys %$stash;
    nice1 "<package $pkg of BEGIN>";
    B::svref_2object($stash)->bwalk;
  }
}

# The files of the main program: with a #line directive not only $0.
# Else its subs and BEGIN blocks were taken as the ones of a module.
sub main_files {
  $mainfile{$0} = 1;
  my $walk; $walk = sub {
    my $op = shift;
    return unless $$op;
    if ($op->isa("B::COP")) {
      my $file = $op->file;
      $mainfile{$file} = $files{$file} = 1 if defined $file and length $file;
    }
    if ($op->flags & OPf_KIDS) {
      for (my $kid = $op->first; $$kid; $kid = $kid->sibling) { $walk->($kid) }
    }
  };
  $walk->(main_root) if ref(main_root) ne "B::NULL";
  undef $walk;
  my $av = begin_av;
  return unless $av->isa("B::AV");
  my $main = ${ main_cv() };
  # Not a loaded file: the BEGIN blocks of PerlIO/encoding.pm, loaded for a
  # layer by use open, have the main program as outside too. It was taken
  # as compiled, kept in %INC and not loaded again: Unknown PerlIO layer
  # "encoding".
  my %loaded = map { $_ => 1 } grep { defined and !ref } values %INC;
  for ($av->ARRAY) {
    next unless ref($_) eq "B::CV" and ${ $_->OUTSIDE } == $main;
    next if $loaded{ $_->FILE };
    $mainfile{ $_->FILE } = $files{ $_->FILE } = 1;
  }
}

# BEGIN { package Foo; $INC{"Foo.pm"} = 1 } marks a package of the compiled
# file as loaded. Such a block is not run again at load-time, but the
# use Foo; after it is: Can't locate Foo.pm in @INC. So store the entries
# of %INC which are no loaded file.
sub save_inc {
  return if $includeall;
  for my $k ( sort keys %INC ) {
    my $v = $INC{$k};
    next unless defined $v and !ref $v;
    next if -f $v and !$mainfile{$v};
    my $valix = B::svref_2object( \$INC{$k} )->ix;
    asm "newpv", pvstring $k;
    asm "inc_store", $valix;
  }
}

sub save_begin {
  my $av;
  # The parser of cperl had Unicode::UCD loaded for the script of a unicode
  # name. At run-time it is needed again, for bless [], "Name" or a
  # glob by name: load it before, not inside of the op.
  asm "ucd_scripts"
    if $Config{usecperl} and $] >= 5.031006 and $INC{'Unicode/UCD.pm'};
  save_inc;
  if ( ITHREADS and $PERL522 ) {
    my $padlist = main_cv->PADLIST;
    my $pad = $$padlist ? ( $padlist->ARRAY )[1] : undef;
    $begin_main_pad = $$pad if $pad and $$pad;
  }
  if ( ( $av = begin_av )->isa("B::AV") and $av->ARRAY) {
    nice '<push_begin>';
    if ($savebegins) {
      for ( $av->ARRAY ) {
        next unless $mainfile{ $_->FILE };
        begin_packages($_);
        asm "push_begin", begin_ix($_);
        begin_stubs_fill();
      }
    }
    else {
      for ( $av->ARRAY ) {
        next unless $mainfile{ $_->FILE };

        # XXX BEGIN { goto A while 1; A: }
        for ( my $op = $_->START ; $$op ; $op = $op->next ) {
	  # 1. push|unshift @INC, "libpath"
	  if ($op->name eq 'gv') {
            my $gv = B::class($op) eq 'SVOP'
                  ? $op->gv
                  : ( ( $_->PADLIST->ARRAY )[1]->ARRAY )[ $op->padix ];
	    # since 5.22 a gv op may hold a reference to its sub instead
	    next unless $$gv and $gv->isa("B::GV");
	    nice1 '<gv '.$gv->NAME.'>';
            asm "incav", inc_gv->AV->ix if $gv->NAME eq 'INC';
	  }
	  # 2. use|require
	  if (!$includeall) {
	    next unless $op->name eq 'require' ||
              # eval "use Module"; or eval "sub name { }";
              $op->name eq 'entereval' ||
              # this kludge needed for tests
              $op->name eq 'gv' && do {
                my $gv = B::class($op) eq 'SVOP'
                  ? $op->gv
                  : ( ( $_->PADLIST->ARRAY )[1]->ARRAY )[ $op->padix ];
                $$gv && $gv->NAME =~ /use_ok|plan/;
              };
              nice1 '<require in BEGIN>';
              begin_packages($_) if $_;
              asm "push_begin", begin_ix($_) if $_;
              begin_stubs_fill();
              last;
	   }
        }
      }
    }
  }
  $begin_main_pad = 0;
  for my $sv ( splice @late_svs ) { $sv->ix }
}

sub save_init_end {
  my $av;
  if ( ( $av = init_av )->isa("B::AV") and $av->ARRAY ) {
    nice '<push_init>';
    for ( $av->ARRAY ) {
      next unless $mainfile{ $_->FILE };
      asm "push_init", $_->ix;
    }
  }
  if ( ( $av = end_av )->isa("B::AV") and $av->ARRAY ) {
    nice '<push_end>';
    for ( $av->ARRAY ) {
      next unless $mainfile{ $_->FILE };
      asm "push_end", $_->ix;
    }
  }
}

################### perl 5.6 backport only ###################################

sub B::GV::bytecodecv {
  my $gv = shift;
  my $cv = $gv->CV;
  if ( $$cv && !( $gv->FLAGS & 0x80 ) ) { # GVf_IMPORTED_CV / && !saved($cv)
    if ($debug{cv}) {
      bwarn(sprintf( "saving extra CV &%s::%s (0x%x) from GV 0x%x\n",
        $gv->STASH->NAME, $gv->NAME, $$cv, $$gv ));
    }
    $gv->bsave;
  }
}

sub symwalk {
  no strict 'refs';
  my $ok = 1
    if grep { ( my $name = $_[0] ) =~ s/::$//; $_ eq $name; } @packages;
  if ( grep { /^$_[0]/; } @packages ) {
    walksymtable( \%{"$_[0]"}, "desired", \&symwalk, $_[0] );
  }
  bwarn("considering $_[0] ... " . ( $ok ? "accepted\n" : "rejected\n" ))
    if $debug{b};
  $ok;
}

################### end perl 5.6 backport ###################################

sub compile {
  my ( $head, $scan, $keep_syn, $module );
  my $cwd = '';
  $files{$0} = 1;
  $DB::single=1 if defined &DB::DB;
  # includeall mode (without require):
  if ($includeall) {
    # add imported symbols => values %INC
    $files{$_} = 1 for values %INC;
  }

  sub keep_syn {
    $keep_syn         = 1;
    $fat_ops          = 1;
    *B::OP::bsave     = *B::OP::bsave_fat;
    *B::UNOP::bsave   = *B::UNOP::bsave_fat;
    *B::BINOP::bsave  = *B::BINOP::bsave_fat;
    #*B::LISTOP::bsave = *B::LISTOP::bsave_fat;
    #*B::LOGOP::bsave  = *B::LOGOP::bsave_fat;
    #*B::PMOP::bsave   = *B::PMOP::bsave_fat;
  }
  sub bwarn { print STDERR "Bytecode.pm: @_\n" unless $quiet; }

  for (@_) {
    if (/^-q(q?)/) {
      $quiet = 1;
    }
    elsif (/^-S/) {
      $debug{Comment} = 1;
      $debug{-S} = 1;
      *newasm = *endasm = sub { };
      *asm = sub($;$$) {
        undef $_[2] if defined $_[2] and $quiet;
        ( defined $_[2] )
          ? print $_[0], " ", $_[1], "\t# ", $_[2], "\n"
          : print "@_\n";
      };
      *nice = sub ($) { print "\n# @_\n" unless $quiet; };
      *nice1 = sub ($) { print "# @_\n" unless $quiet; };
    }
    elsif (/^-v/) {
      warn "conflicting -q ignored" if $quiet;
      *nice = sub ($) { print "\n# @_\n"; print STDERR "@_\n" };
      *nice1 = sub ($) { print "# @_\n"; print STDERR "@_\n" };
    }
    elsif (/^-H/) {
      require ByteLoader;
      my $version = $ByteLoader::VERSION;
      $head = "#! $^X
use ByteLoader '$ByteLoader::VERSION';
";

      # Maybe: Fix the plc reader, if 'perl -MByteLoader <.plc>' is called
    }
    elsif (/^-k/) {
      keep_syn() if !$PERL510 or $PERL522;
    }
    elsif (/^-m/) {
      $module = 1;
    }
    elsif (/^-o(.*)$/) {
      open STDOUT, ">$1" or die "open $1: $!";
    }
    elsif (/^-F(.*)$/) {
      $files{$1} = 1;
    }
    elsif (/^-i/) {
      $includeall = 1;
    }
    elsif (/^-D(.*)$/) {
      $debug{$1}++;
    }
    elsif (/^-s(.*)$/) {
      $scan = length($1) ? $1 : $0;
    }
    elsif (/^-b/) {
      $savebegins = 1;
    } # this is here for the testsuite
    elsif (/^-TI/) {
      $T_inhinc = 1;
    }
    elsif (/^-TF(.*)/) {
      my $thatfile = $1;
      *B::COP::file = sub { $thatfile };
    }
    # Use -m instead for modules
    elsif (/^-u(.*)/ and $PERL56) {
      my $arg ||= $1;
      push @packages, $arg;
    }
    else {
      bwarn "Ignoring '$_' option";
    }
  }
  # Since 5.22 always keep the syntax tree: op_free() walks the kids
  # (find_and_forget_pmops of the shared root of a freed closure), and so
  # do goto, the uninitialized warnings and B.
  keep_syn() if $PERL522 and !$keep_syn;
  if ($scan) {
    my $f;
    if ( open $f, $scan ) {
      while (<$f>) {
        /^#\s*line\s+\d+\s+("?)(.*)\1/ and $files{$2} = 1;
        /^#/ and next;
        if ( /\bgoto\b\s*[^&]/ && !$keep_syn ) {
          bwarn "keeping the syntax tree: \"goto\" op found";
          keep_syn;
        }
      }
    }
    else {
      bwarn "cannot rescan '$scan'";
    }
    close $f;
  }
  binmode STDOUT;
  return sub {
    # BEGIN { $_ = 'foo' }, before the loops below use it
    my $defsv = $_;
    # BEGIN { select STDERR }: the bytecode is printed to STDOUT
    my $selected = select STDOUT;
    # The handlers of the program are saved, but not called by the compiler:
    # BEGIN { $SIG{__DIE__} = sub { print "D\n" } } printed into the bytecode
    # with every die in an eval of the compiler.
    my ( $warnhook, $diehook ) = $PERL56 ? () : ( B::warnhook(), B::diehook() );
    local @SIG{qw(__WARN__ __DIE__)};
    ByteLoader::compile_hooks(0) if $bl_hooks;
    if ($debug{-S}) {
      my $header = B::Assembler::gen_header_hash;
      asm sprintf("#%-10s\t","magic").sprintf("0x%x",$header->{magic});
      for (qw(archname blversion ivsize ptrsize byteorder longsize archflag
              perlversion)) {
	asm sprintf("#%-10s\t",$_).$header->{$_};
      }
    }
    print $head if $head;
    newasm sub { print @_ };

    nice '<incav>' if $T_inhinc;
    asm "incav", inc_gv->AV->ix if $T_inhinc;
    main_files;
    count_begin_refs;
    save_begin;
    #asm "incav", inc_gv->AV->ix if $T_inhinc;
    nice '<end_begin>';
    if (!$PERL56) {
      defstash->bwalk;
    } else {
      if ( !@packages ) {
        # support modules?
	@packages = qw(main);
      }
      for (@packages) {
	no strict qw(refs);
        #B::svref_2object( \%{"$_\::"} )->bwalk;
	walksymtable( \%{"$_\::"}, "bytecodecv", \&symwalk );
      }
      walkoptree( main_root, "bsave" ) unless ref(main_root) eq "B::NULL";
    }

    # The output and input variables set at compile-time, BEGIN { $| = 1 }.
    # Assigned with their magic. Not $, and $", which O localizes without
    # keeping their values, as it does for $\.
    # And $^W of -w or BEGIN { $^W = 1 }, $^I, $^F, $^L, $^A and $^P.
    if ( $PERL510 ) {
      no strict;
      my %default = ( "|" => 0, "\\" => undef, "/" => "\n", ";" => "\034", "_" => undef,
                      "\cW" => 0, "\cI" => undef, "\cF" => 2, "\cL" => "\f", "\cA" => "",
                      "\cP" => 0 );
      $defsv = undef if ref $defsv or ref( \$defsv ) eq 'GLOB';
      for my $name ( sort keys %default ) {
        my ( $val, $def ) = ( $name eq "\\" ? $O::savebackslash
                              : $name eq "_" ? $defsv : ${"main::$name"}, $default{$name} );
        next if !defined $val and !defined $def;
        next if defined $val and defined $def and $val eq $def;
        # one SV for each value: the ix is cached by address
        push @B::Bytecode::special_values, \( my $copy = $val );
        my $svix = B::svref_2object( $B::Bytecode::special_values[-1] )->ix;
        my $gvix = B::svref_2object( \*{"main::$name"} )->ix;
        asm "ldsv", $varix = $gvix unless $gvix == $varix;
        asm "gv_sv_assign", $svix;
      }
    }
    asm "signal", cstring "__WARN__"    # XXX
      if !$PERL56 and $warnhook->ix;
    # The other handlers set at compile-time, BEGIN { $SIG{INT} = sub ... }
    if ( !$PERL56 ) {
      my $die = $diehook;
      if ( $$die and my $ix = $die->ix ) {
        asm "ldsv", $varix = $ix unless $ix == $varix;
        asm "signal", cstring "__DIE__";
      }
      for my $sig ( grep { !/^__/ and defined $SIG{$_} and $SIG{$_} ne "DEFAULT" } sort keys %SIG ) {
        next if $sig eq "FPE" and $SIG{$sig} eq "IGNORE";    # of perl
        my $ix = B::svref_2object( \$SIG{$sig} )->ix or next;
        asm "ldsv", $varix = $ix unless $ix == $varix;
        asm "signal", cstring $sig;
      }
    }
    # cperl: the scripts of the unicode identifiers of the program, the
    # first one seen and the ones of use utf8 'Script'. A string eval
    # checks its identifiers against them: without any, each was valid.
    if ( $Config{usecperl} and !$module ) {
      no strict 'refs';
      B::svref_2object( \*{"utf8::SCRIPTS"} )->ix(1)
        if grep { !/^(?:Common|Inherited|Latin)\z/ } keys %{"utf8::SCRIPTS"};
    }
    if ( $PERL510 and !$module and my $sub = begin_state_sub($selected) ) {
      nice '<begin_state>';
      asm "push_begin", B::svref_2object($sub)->ix;
    }
    save_init_end;

    unless ($module) {
      $B::Bytecode::curcv = main_cv;
      nice '<main_start>';
      asm "main_start", $PERL56 ? main_start->ix : main_start->opwalk;
      #asm "main_start", main_start->opwalk;
      nice '<main_root>';
      asm "main_root",  main_root->ix;
      nice '<main_cv>';
      asm "main_cv",    main_cv->ix;
      nice '<curpad>';
      asm "curpad",     ( comppadlist->ARRAY )[1]->ix;
    }
    late_regcomp();
    # Only a change of @ISA enters a class into PL_isarev of its parents.
    # Without, a method redefined at run-time in a parent was not seen by
    # a class with BEGIN { @ISA = 'Parent' } which had it cached.
    for my $ix (@isa_avs) {
      asm "ldsv", $varix = $ix unless $ix == $varix;
      asm "isa_changed";
    }
    # cperl: the dispatchers of the multi protos, with all candidates loaded
    for my $ix (@multi_protos) {
      asm "ldsv", $varix = $ix unless $ix == $varix;
      asm "xcv_multi_rebuild";
    }
    # close the readonly stashes after all their GVs
    for (@readonly_stashes) {
      my ($ix, $flags) = @$_;
      asm "ldsv", $varix = $ix unless $ix == $varix;
      asm "sv_flags", $flags, as_hex($flags);
    }
    asm "dowarn", dowarn unless $PERL56;
    # $^H at run-time is the one at the end of the compilation, 0x100
    # without a pragma in the file scope: it was 0
    asm "main_hints", $^H & 0xffffffff if $PERL510 and !$module;

    {
      no strict 'refs';
      nice "<DATA>";
      my $dh = $PERL56 ? *main::DATA : *{ defstash->NAME . "::DATA" };
      # package Name; ... __DATA__ is Name::DATA: of the last statement
      my $datapkg;
      if ( !$PERL56 and !defined fileno($dh) and ref(main_root) ne "B::NULL" ) {
        my $last;
        for ( my $op = main_root->first ; $$op ; $op = $op->sibling ) {
          $op = $op->first if $op->name eq 'lineseq' and !$last;
          $last = $op if $op->isa('B::COP');
        }
        my $pkg = $last ? $last->stashpv : undef;
        if ( defined $pkg and $pkg ne 'main' and exists ${"$pkg\::"}{DATA}
          and defined fileno( *{"$pkg\::DATA"} ) )
        {
          $datapkg = $pkg;
          $dh      = *{"$pkg\::DATA"};
        }
      }
      # also an empty __DATA__ section: readline() on unopened filehandle
      if ( defined $datapkg ) {
        local undef $/;
        my $name = $datapkg;
        utf8::encode($name) if utf8::is_utf8($name);
        asm "newpv", pvstring $name;
        asm "data", ord 'P';
        print <$dh>;
      }
      elsif ( $PERL56 ? !eof $dh : defined fileno($dh) ) {
        local undef $/;
        asm "data", ord 'D' if !$PERL56;
        print <$dh>;
      }
      else {
        asm "ret";
      }
    }

    endasm;
  }
}

1;

=head1 NAME

B::Bytecode - Perl compiler's bytecode backend

=head1 SYNOPSIS

B<perl -MO=Bytecode>[B<,-H>][B<,-o>I<script.plc>] I<script.pl>

=head1 DESCRIPTION

Compiles a Perl script into a bytecode format that could be loaded
later by the ByteLoader module and executed as a regular Perl script.
This saves time for the optree parsing and compilation and space for
the sourcecode in memory.

Since perl 5.22 the pads are lists of pad names, the C<op_aux> arrays of
C<multideref>, C<multiconcat> and C<signature> hold pointers, and subs
may be stored as references in their stash. B::Bytecode 1.18 saves
them, so that programs with lexical variables, closures, signatures and
string evals run again, also the fields of cperl classes. [cperl #438]

=head1 EXAMPLE

    $ perl -MO=Bytecode,-H,-ohi -e 'print "hi!\n"'
    $ perl hi
    hi!

=head1 OPTIONS

=over 4

=item B<-H>

Prepend a C<use ByteLoader VERSION;> line to the produced bytecode.
This way you will not need to add C<-MByteLoader> to your perl command-line.
Such a F<.plc> must not be run with C<-MByteLoader>.

=item B<-i> includeall

Include all used packages and its symbols. Does no run-time require from
BEGIN blocks (C<use> package).

This creates bigger and more independent code, but is more error prone and
does not support pre-compiled C<.pmc> modules.

It is highly recommended to use C<-i> together with C<-b> I<safebegin>.

=item B<-b> savebegin

Save all the BEGIN blocks.

Normally only BEGIN blocks that C<require>
other files (ex. C<use Foo;>) or push|unshift
to @INC are saved.

=item B<-k>

Keep the syntax tree - it is stripped by default before 5.22.
Since 5.22 the syntax tree is always kept, as C<op_free> of the shared
optree of a freed closure, the variable names of the uninitialized
warnings and C<goto> need it.

=item B<-o>I<outfile>

Put the bytecode in <outfile> instead of dumping it to STDOUT.

=item B<-s>

Scan the script for C<# line ..> directives and for <goto LABEL>
expressions. When gotos are found keep the syntax tree.

=item B<-S>

Output assembler source rather than piping it through the assembler
and outputting bytecode.
Without C<-q> the assembler source is commented.

=item B<-m>

Compile to a F<.pmc> module rather than to a single standalone F<.plc> program.

Currently this just means that the bytecodes for initialising C<main_start>,
C<main_root>, C<main_cv> and C<curpad> are omitted.

=item B<-u>I<package>

"use package." Might be needed of the package is not automatically detected.

=item B<-F>I<file>

Include file. If not C<-i> define all symbols in the given included
source file. C<-i> would all included files,
C<-F> only a certain file - full path needed.

=item B<-q>

Be quiet.

=item B<-v>

Be verbose.

=item B<-TI>

Restore full @INC for running within the CORE testsuite.

=item B<-TF> I<cop file>

Set the COP file - for running within the CORE testsuite.

=item B<-Do>

OPs, prints each OP as it's processed

=item B<-DM>

Debugging flag for more verbose STDERR output.

B<M> for Magic and Matches.

=item B<-DG>

Debug GV's

=item B<-DA>

Set developer B<A>ssertions, to help find possible obj-indices out of range.

=back

=head1 KNOWN BUGS

=over 4

=item *

The C layout of cperl C<:native> classes is not saved.

=item *

The hints hash C<%^H> of the COPs is not saved, so C<(caller)[10]> and
the hints of string evals miss it. The C<$^H> hints and the feature
bits are saved.

=item *

5.10 threaded fails with setting the wrong MATCH op_pmflags
5.10 non-threaded fails calling anoncode, ...

=item *

C<BEGIN { goto A: while 1; A: }> won't even compile.

=item *

C<?...?> and C<reset> do not work as expected.

=item *

variables in C<(?{ ... })> constructs are not properly scoped.

=item *

Scripts that use source filters will fail miserably.

=item *

Special GV's fail.

=back

=head1 NOTICE

There are also undocumented bugs and options.

=head1 AUTHORS

Originally written by Malcolm Beattie 1996 and
modified by Benjamin Stuhl <sho_pi@hotmail.com>.

Rewritten by Enache Adrian <enache@rdslink.ro>, 2003 a.d.

Enhanced by Reini Urban <rurban@cpan.org>, 2008-2012

=cut

# Local Variables:
#   mode: cperl
#   cperl-indent-level: 2
#   fill-column: 100
# End:
# vim: expandtab shiftwidth=2:
