#      Stackobj.pm
#
#      Copyright (c) 1996 Malcolm Beattie
#      Copyright (c) 2010 Reini Urban
#      Copyright (c) 2012, 2013, 2014, 2015 cPanel Inc
#
#      You may distribute under the terms of either the GNU General Public
#      License or the Artistic License, as specified in the README file.
#
package B::Stackobj;

our $VERSION = '1.14';

use Exporter ();
@ISA       = qw(Exporter);
our @EXPORT_OK = qw(set_callback T_UNKNOWN T_NUM T_INT T_STR VALID_UNSIGNED
  VALID_INT VALID_NUM VALID_STR VALID_SV REGISTER TEMPORARY SHARED VALID_SPEC);
our %EXPORT_TAGS = (
  types => [qw(T_UNKNOWN T_NUM T_INT T_STR)],
  flags => [
    qw(VALID_INT VALID_NUM VALID_STR VALID_SV
      VALID_UNSIGNED REGISTER TEMPORARY SHARED VALID_SPEC)
  ]
);

use strict;
use B qw(SVf_IOK SVf_NOK SVf_IVisUV SVf_ROK SVf_POK);
use B::C qw(ivx nvx);
use Config;

# Types
sub T_UNKNOWN () { 0 }
sub T_INT ()     { 1 }
sub T_NUM ()     { 2 }
sub T_STR ()     { 3 }
sub T_SPECIAL () { 4 }

# Flags
sub VALID_INT ()      { 0x01 }
sub VALID_UNSIGNED () { 0x02 }
sub VALID_NUM ()      { 0x04 }
sub VALID_STR ()      { 0x08 }
sub VALID_SV ()       { 0x10 }
sub REGISTER ()       { 0x20 }    # no implicit write-back when calling subs
sub TEMPORARY ()      { 0x40 }    # no implicit write-back needed at all
sub SAVE_INT ()       { 0x80 }    # if int part needs to be saved at all
sub SAVE_NUM ()       { 0x100 }   # if num part needs to be saved at all
sub SAVE_STR ()       { 0x200 }   # if str part needs to be saved at all
# A lexical which other code sees: captured by a closure, a named sub or a
# format, or with a reference to it. Magic, as the FETCH of a tied operand
# of an inlined op, runs such code without a call: no store into its SV
# is pending, and its value is read from the SV each time.
sub SHARED ()         { 0x400 }
# A speculated integer: the C variable iv holds the value as long as the
# function runs its integers in C, bc_gen is 0. After the first integer
# overflow, or with any other value than an IV, bc_gen is 1, and the SV
# holds the value, any number. Without VALID_SV the SV is only written
# with bc_gen. Not together with VALID_INT, which is an exact integer.
# Only of an untyped lexical or an op target, see spec_binop in B::CC.
sub VALID_SPEC ()     { 0x800 }

# no backtraces to avoid compiler pollution
#use Carp qw(confess);
sub confess {
  if (exists &Carp::confess) {
    goto &Carp::confess;
  } else {
    die @_."\n";
  }
}

#
# Callback for runtime code generation
#

my $runtime_callback = sub { confess "set_callback not yet called" };
# Returns the C code which leaves the speculated integers, set by B::CC
our $spec_deopt = sub { confess "spec_deopt not set" };
# Set by B::CC for the ops of an eval block or a try: a store into a lexical
# is not pending there. A die in the block, also of inlined code, continues
# behind it without the C variables which were set in the block.
our $in_try;
# Set while the left arg of += or -=, or a lexical at the join of two paths
# is loaded: undef is 0 without a warning
our $no_uninit;
sub set_callback (&) { $runtime_callback = shift }
sub runtime { &$runtime_callback(@_) }

#
# Methods
#

# The stack holds generally only the string ($sv->save) representation of the B object,
# for the types sv, int, double, numeric and sometimes bool.
# Special subclasses keep the B obj, like Const

sub write_back { confess "stack object does not implement write_back" }

sub invalidate {
  shift->{flags} &= ~( VALID_INT | VALID_UNSIGNED | VALID_NUM | VALID_STR | VALID_SPEC );
}

sub invalidate_int {
  shift->{flags} &= ~( VALID_INT | VALID_UNSIGNED | VALID_SPEC );
}

sub invalidate_double {
  shift->{flags} &= ~( VALID_NUM );
}

sub invalidate_str {
  shift->{flags} &= ~( VALID_STR );
}

sub as_sv {
  my $obj = shift;
  if ( !( $obj->{flags} & VALID_SV ) ) {
    $obj->write_back;
    $obj->{flags} |= VALID_SV;
  }
  return $obj->{sv};
}

sub as_obj {
  return shift->{obj};
}

# 'i' for an exact C integer, see num_kind. 'x' for a speculated one: its
# iv is the integer unless bc_gen is set, see as_spec. Else ''.
sub spec_kind {
  my $obj  = shift;
  my $kind = $obj->num_kind;
  return 'i' if $kind eq 'i';
  return '' if $kind or ref $obj ne 'B::Stackobj::Padsv' or $obj->{type} != T_UNKNOWN;
  return 'x' if $obj->{flags} & VALID_SPEC;
  return $obj->{spec} && !( $obj->{flags} & VALID_UNSIGNED ) ? 'x' : '';
}

# The conversions of a speculated integer read the SV with bc_gen, as for
# any other untyped value.
sub as_int {
  my $obj = shift;
  $obj->load_spec
    if $obj->{spec} and !( $obj->{flags} & ( VALID_INT | VALID_SPEC ) );
  return "(UNLIKELY(bc_gen) ? SvIV($obj->{sv}) : $obj->{iv})"
    if $obj->{flags} & VALID_SPEC;
  if ( !( $obj->{flags} & VALID_INT ) ) {
    $obj->load_int;
    $obj->{flags} |= VALID_INT | SAVE_INT;
    $obj->{flags} &= ~VALID_INT if $obj->{flags} & SHARED;
  }
  return $obj->{iv};
}

sub as_double {
  my $obj = shift;
  return "(UNLIKELY(bc_gen) ? SvNV($obj->{sv}) : (NV)$obj->{iv})"
    if $obj->{flags} & VALID_SPEC and !( $obj->{flags} & VALID_NUM );
  if ( !( $obj->{flags} & VALID_NUM ) ) {
    $obj->load_double;
    $obj->{flags} |= VALID_NUM | SAVE_NUM;
    $obj->{flags} &= ~VALID_NUM if $obj->{flags} & SHARED;
  }
  return $obj->{nv};
}

sub as_str {
  my $obj = shift;
  if ( !( $obj->{flags} & VALID_STR ) ) {
    $obj->load_str;
    $obj->{flags} |= VALID_STR | SAVE_STR;
  }
  return $obj->{sv};
}

sub as_numeric {
  my $obj = shift;
  return $obj->{type} == T_INT ? $obj->as_int : $obj->as_double;
}

# 'i' or 'n' if the C value of the object is its value, an IV or an NV: a
# typed lexical, a number constant, a bool, a native element, or the pending
# result of an inlined op. '' for any SV: it may be a string, a UV, a
# reference with overloading or magical, so its number needs a check.
sub num_kind {
  my $obj = shift;
  my ( $type, $flags ) = ( $obj->{type}, $obj->{flags} );
  return ''  if $flags & ( VALID_UNSIGNED | VALID_SPEC );
  return 'i' if $type == T_INT;
  return 'n' if $type == T_NUM;
  return ''  if $flags & VALID_SV or ref $obj ne 'B::Stackobj::Padsv';
  return $flags & VALID_INT ? 'i' : $flags & VALID_NUM ? 'n' : '';
}

sub as_bool {
  my $obj = shift;
  if ( $obj->{flags} & VALID_INT ) {
    return $obj->{iv};
  }
  return "(UNLIKELY(bc_gen) ? SvTRUE($obj->{sv}) : $obj->{iv} != 0)"
    if $obj->{flags} & VALID_SPEC;
  if ( $obj->{flags} & VALID_NUM ) {
    return $obj->{nv};
  }
  return sprintf( "(SvTRUE(%s))", $obj->as_sv );
}

#
# Debugging methods
#
sub peek {
  my $obj   = shift;
  my $type  = $obj->{type};
  my $flags = $obj->{flags};
  my @flags;
  if ( $type == T_UNKNOWN ) {
    $type = "T_UNKNOWN";
  }
  elsif ( $type == T_INT ) {
    $type = "T_INT";
  }
  elsif ( $type == T_NUM ) {
    $type = "T_NUM";
  }
  elsif ( $type == T_STR ) {
    $type = "T_STR";
  }
  else {
    $type = "(illegal type $type)";
  }
  push( @flags, "VALID_INT" )    if $flags & VALID_INT;
  push( @flags, "VALID_SPEC" )   if $flags & VALID_SPEC;
  push( @flags, "VALID_NUM" )    if $flags & VALID_NUM;
  push( @flags, "VALID_STR" )    if $flags & VALID_STR;
  push( @flags, "VALID_SV" )     if $flags & VALID_SV;
  push( @flags, "REGISTER" )     if $flags & REGISTER;
  push( @flags, "TEMPORARY" )    if $flags & TEMPORARY;
  @flags = ("none") unless @flags;
  return sprintf( "%s type=$type flags=%s sv=$obj->{sv} iv=$obj->{iv} nv=$obj->{nv}",
    B::class($obj), join( "|", @flags ) );
}

sub minipeek {
  my $obj   = shift;
  my $type  = $obj->{type};
  my $flags = $obj->{flags};
  if ( $type == T_INT || $flags & VALID_INT ) {
    return $obj->{iv};
  }
  elsif ( $type == T_NUM || $flags & VALID_NUM ) {
    return $obj->{nv};
  }
  else {
    return $obj->{sv};
  }
}

#
# Caller needs to ensure that set_int, set_double,
# set_numeric and set_sv are only invoked on legal lvalues.
#
# A pending store to an untyped user lexical may not be dropped by the next
# store. It may be tied.
sub flush_store {
  my $obj = shift;
  $obj->write_back
    if ref $obj eq 'B::Stackobj::Padsv'
    and $obj->{type} == T_UNKNOWN
    and !$obj->{spec}    # not tied
    and !( $obj->{flags} & ( TEMPORARY | VALID_SV ) );
}

# The C literal for a number, or the unchanged C expression
sub int_expr {
  my $expr = shift;
  # bullshit detector for non numeric expr, expr 'lnv0 + rnv0'
  return $expr if $expr =~ /[ a-dfzA-DF-Z]/; # looks not like number
  my $sval = B::C::ivx($expr);
  return ( $sval eq '0' and $expr ) ? $expr : $sval;
}

sub double_expr {
  my $expr = shift;
  # bullshit detector for non numeric expr, expr 'lnv0 + rnv0'
  return $expr if $expr !~ /^-?(Inf|NaN)$/i and $expr =~ /[ a-dfzA-DF-Z]/;
  my $sval = B::C::nvx($expr);
  return ( $sval eq '0' and $expr ) ? $expr : $sval;
}

# A number is stored into the C variable of an untyped lexical, and into its
# SV later. If the SV holds a reference, the object is destroyed now as in
# perl: my $o = bless []; $o = 1; called DESTROY at the next write-back.
sub release_ref {
  my $obj = shift;
  return unless ref($obj) eq 'B::Stackobj::Padsv' and $obj->{type} == T_UNKNOWN;
  return if $obj->{spec};    # only integers
  return if $obj->{flags} & TEMPORARY or !( $obj->{flags} & VALID_SV );
  runtime( "if (UNLIKELY(SvROK($obj->{sv}))) sv_unref_flags($obj->{sv}, SV_IMMEDIATE_UNREF);" );
}

sub set_int {
  my ( $obj, $expr, $unsigned ) = @_;
  $obj->flush_store;
  my $sval = int_expr($expr);
  if ( $obj->{flags} & SHARED ) {
    runtime( sprintf( "sv_set%sv_mg($obj->{sv}, $sval);", $unsigned ? "u" : "i" ) );
    $obj->{flags} = ( $obj->{flags} & ~( VALID_INT | VALID_NUM | VALID_UNSIGNED ) ) | VALID_SV;
    return;
  }
  runtime("$obj->{iv} = $sval;");
  $obj->release_ref;    # after the expression, which may read the SV
  $obj->{flags} &= ~( VALID_SV | VALID_NUM | VALID_SPEC );
  $obj->{flags} |= VALID_INT | SAVE_INT;
  $obj->{flags} |= VALID_UNSIGNED if $unsigned;
  $obj->store_in_try if $in_try;
}

sub store_in_try {
  my $obj = shift;
  $obj->write_back
    if ref $obj eq 'B::Stackobj::Padsv' and !( $obj->{flags} & ( TEMPORARY | REGISTER ) );
}

# The speculated integer of an op, in the branch without bc_gen. In the
# other branch the op has stored its value into the SV.
sub set_spec {
  my ( $obj, $expr ) = @_;
  runtime("$obj->{iv} = $expr;");
  $obj->{flags} &= ~( VALID_SV | VALID_INT | VALID_UNSIGNED | VALID_NUM | VALID_STR );
  $obj->{flags} |= VALID_SPEC | SAVE_INT;
}

sub set_double {
  my ( $obj, $expr ) = @_;
  $obj->flush_store;
  my $sval = double_expr($expr);
  if ( $obj->{flags} & SHARED ) {
    runtime("sv_setnv_mg($obj->{sv}, $sval);");
    $obj->{flags} = ( $obj->{flags} & ~( VALID_INT | VALID_NUM | VALID_UNSIGNED ) ) | VALID_SV;
    return;
  }
  runtime("$obj->{nv} = $sval;");
  $obj->release_ref;
  $obj->{flags} &= ~( VALID_SV | VALID_INT | VALID_SPEC );
  $obj->{flags} |= VALID_NUM | SAVE_NUM;
  $obj->store_in_try if $in_try;
}

sub set_numeric {
  my ( $obj, $expr ) = @_;
  if ( $obj->{type} == T_INT ) {
    $obj->set_int($expr);
  }
  else {
    $obj->set_double($expr);
  }
}

# With $magic also call the set magic, for a tied lvalue.
sub set_sv {
  my ( $obj, $expr, $magic ) = @_;
  $obj->flush_store;
  runtime( ( $magic ? "SvSetMagicSV" : "SvSetSV" ) . "($obj->{sv}, $expr);" );
  $obj->invalidate;
  $obj->{flags} |= VALID_SV;
}

#
# Stackobj::Padsv
#

@B::Stackobj::Padsv::ISA = 'B::Stackobj';

sub B::Stackobj::Padsv::new {
  my ( $class, $type, $extra_flags, $ix, $iname, $dname ) = @_;
  $extra_flags |= SAVE_INT    if $extra_flags & VALID_INT;
  $extra_flags |= SAVE_NUM if $extra_flags & VALID_NUM;
  bless {
    type  => $type,
    flags => VALID_SV | $extra_flags,
    targ  => $ix,
    sv    => "PL_curpad[$ix]",
    iv    => "$iname",
    nv    => "$dname",
  }, $class;
}

sub B::Stackobj::Padsv::as_obj {
  my $obj = shift;
  my @c = comppadlist->ARRAY;
  my @p = $c[1]->ARRAY;
  return $p[ $obj->{targ} ];
}

# A typed lexical is loaded at the end of each basic block, also when it is
# not yet or not anymore in scope. Then its undef SV is 0, without warning.
sub B::Stackobj::Padsv::load_int {
  my $obj = shift;
  if ( $obj->{flags} & VALID_NUM ) {
    # A pending store of the double first: write_back prefers the int, and
    # stored the truncated value. use integer; my $x = 4.5; $z = $x + 1;
    # left $x as 4 (lib/integer.t).
    $obj->write_back;
    runtime("$obj->{iv} = $obj->{nv};");
  }
  elsif ($no_uninit) {
    runtime("$obj->{iv} = bc_iv_use_left(aTHX_ $obj->{sv});");
  }
  elsif ( $obj->{type} == T_INT or $obj->{type} == T_NUM ) {
    runtime("$obj->{iv} = SvOK($obj->{sv}) ? SvIV($obj->{sv}) : 0;");
  }
  else {
    runtime("$obj->{iv} = SvIV($obj->{sv});");
  }
  $obj->{flags} |= VALID_INT | SAVE_INT;
}

# The C integer of a speculated lexical, {spec}: all its values are
# integers, or the results of +, - and * of such, see flow_analysis in
# B::CC. An exact integer is also stored into the SV with bc_gen. The SV
# is checked: with anything else than an IV the function leaves its
# speculated integers, bc_gen. Not yet assigned it is 0.
sub B::Stackobj::Padsv::load_spec {
  my $obj   = shift;
  my $flags = $obj->{flags};
  my $sv    = $obj->{sv};
  if ( $flags & VALID_INT and !( $flags & ( VALID_UNSIGNED | VALID_SV ) ) ) {
    # the exact integer of a store, not the one of any value in the SV
    runtime("if (UNLIKELY(bc_gen)) sv_setiv_mg($sv, $obj->{iv});");
  }
  else {
    $obj->write_back;
    runtime( sprintf( "BC_SPEC_LOAD(%s, %s, %s);", $sv, $obj->{iv}, &$spec_deopt() ) );
  }
  $obj->{flags} &= ~( VALID_INT | VALID_UNSIGNED | VALID_NUM | VALID_STR );
  $obj->{flags} |= VALID_SPEC | SAVE_INT;
}

# The C variable of a speculated integer, which is only valid without
# bc_gen
sub B::Stackobj::Padsv::as_spec {
  my $obj = shift;
  $obj->load_spec unless $obj->{flags} & VALID_SPEC;
  return $obj->{iv};
}

sub B::Stackobj::Padsv::load_double {
  my $obj   = shift;
  my $flags = $obj->{flags};
  # The int is the value of an int lexical, or of a pending store
  if ( $flags & VALID_INT and ( $obj->{type} == T_INT or !( $flags & VALID_SV ) ) ) {
    runtime( sprintf( "$obj->{nv} = %s$obj->{iv};",
                      $flags & VALID_UNSIGNED ? "(UV)" : "" ) );
  }
  elsif ( $obj->{type} == T_INT or $obj->{type} == T_NUM ) {
    $obj->write_back;
    runtime("$obj->{nv} = SvOK($obj->{sv}) ? SvNV($obj->{sv}) : 0;");
  }
  elsif ($no_uninit) {
    $obj->write_back;
    runtime("$obj->{nv} = bc_nv_use_left(aTHX_ $obj->{sv});");
  }
  else {
    $obj->write_back;
    runtime("$obj->{nv} = SvNV($obj->{sv});");
  }
  $obj->{flags} |= VALID_NUM | SAVE_NUM;
}

sub B::Stackobj::Padsv::load_str {
  my $obj = shift;
  $obj->write_back;
  $obj->{flags} |= VALID_STR | SAVE_STR;
}

sub B::Stackobj::Padsv::save_int {
  my $obj = shift;
  return $obj->{flags} & SAVE_INT;
}

sub B::Stackobj::Padsv::save_double {
  my $obj = shift;
  return $obj->{flags} & SAVE_NUM;
}

sub B::Stackobj::Padsv::save_str {
  my $obj = shift;
  return $obj->{flags} & SAVE_STR;
}

sub B::Stackobj::Padsv::write_back {
  my $obj   = shift;
  my $flags = $obj->{flags};
  return if $flags & VALID_SV;
  # An untyped user lexical may be tied. Typed lexicals and op targets not.
  my $mg = ( $obj->{type} == T_UNKNOWN and !( $flags & TEMPORARY ) ) ? "_mg" : "";
  if ( $flags & VALID_SPEC ) {
    runtime("if (!bc_gen) sv_setiv$mg($obj->{sv}, $obj->{iv});");
  }
  elsif ( $flags & VALID_INT ) {
    if ( $flags & VALID_UNSIGNED ) {
      runtime("sv_setuv$mg($obj->{sv}, $obj->{iv});");
    }
    else {
      runtime("sv_setiv$mg($obj->{sv}, $obj->{iv});");
    }
  }
  elsif ( $flags & VALID_NUM ) {
    runtime("sv_setnv$mg($obj->{sv}, $obj->{nv});");
  }
  elsif ( $flags & VALID_STR ) {
    ;
  }
  else {
    confess "write_back failed for lexical @{[$obj->peek]}\n";
  }
  $obj->{flags} |= VALID_SV;
}

#
# Stackobj::Const
#

@B::Stackobj::Const::ISA = 'B::Stackobj';

sub B::Stackobj::Const::new {
  my ( $class, $sv ) = @_;
  my $obj = bless {
    flags => 0,
    sv    => $sv,    # holds the SV object until write_back happens
    obj   => $sv
  }, $class;
  if ( ref($sv) eq "B::SPECIAL" ) {
    $obj->{type} = T_SPECIAL;
  }
  else {
    my $svflags = $sv->FLAGS;
    if ( $svflags & SVf_IOK ) {
      $obj->{flags} = VALID_INT | VALID_NUM;
      $obj->{type}  = T_INT;
      if ( $svflags & SVf_IVisUV ) {
        $obj->{flags} |= VALID_UNSIGNED;
        $obj->{nv} = $obj->{iv} = $sv->UVX;
      }
      else {
        $obj->{nv} = $obj->{iv} = $sv->IV;
      }
    }
    elsif ( $svflags & SVf_NOK ) {
      $obj->{flags} = VALID_INT | VALID_NUM;
      $obj->{type}  = T_NUM;
      $obj->{iv}    = $sv->NV;
      # the C literal with all its digits: as string it has only 15, and
      # $x == 0.30000000000000004 was false
      $obj->{nv}    = nvx( $sv->NV );
    }
    elsif ( $svflags & SVf_POK ) {
      $obj->{flags} = VALID_STR;
      $obj->{type}  = T_STR;
      $obj->{sv}    = $sv;
    }
    else {
      $obj->{type} = T_UNKNOWN;
    }
  }
  return $obj;
}

sub B::Stackobj::Const::write_back {
  my $obj = shift;
  return if $obj->{flags} & VALID_SV;

  # Save the SV object and replace $obj->{sv} by its C source code name
  $obj->{sv} = $obj->{obj}->save;
  # Not VALID_INT nor VALID_NUM: the iv and nv of a string are not loaded.
  # A string constant as condition after it was pushed gave "if (!)"
  $obj->{flags} |= VALID_SV;
}

# The truth of a string is not the one of its number: "0.0", "abc"
sub B::Stackobj::Const::as_bool {
  my $obj = shift;
  my $type = $obj->{type};
  if ( $type == T_INT or $type == T_NUM ) {
    return $obj->{iv} if $obj->{flags} & VALID_INT and length $obj->{iv};
    return $obj->{nv} if $obj->{flags} & VALID_NUM and length $obj->{nv};
  }
  return sprintf( "(SvTRUE(%s))", $obj->as_sv );
}

sub B::Stackobj::Const::load_int {
  my $obj = shift;
  # &PL_sv_undef, &PL_sv_yes or &PL_sv_no as number: !1 + 1
  if ( ref( $obj->{obj} ) eq "B::SPECIAL" ) {
    $obj->{iv} = sprintf( "SvIV(%s)", $obj->{obj}->save );
  }
  elsif ( ref( $obj->{obj} ) eq "B::RV" or ($] >= 5.011 and $obj->{obj}->FLAGS & SVf_ROK)) {
    # A reference as number at run-time: the 1 of use bigint is an object
    # with overloading, $r->[1] took the element 0.
    $obj->{iv} = sprintf( "SvIV(%s)", $obj->{obj}->save );
  }
  else {
    $obj->{iv} = int( $obj->{obj}->PV );
  }
  $obj->{flags} |= VALID_INT;
}

sub B::Stackobj::Const::load_double {
  my $obj = shift;
  if ( ref( $obj->{obj} ) eq "B::SPECIAL" ) {
    $obj->{nv} = sprintf( "SvNV(%s)", $obj->{obj}->save );
  }
  elsif ( ref( $obj->{obj} ) eq "B::RV" or ($] >= 5.011 and $obj->{obj}->FLAGS & SVf_ROK)) {
    $obj->{nv} = sprintf( "SvNV(%s)", $obj->{obj}->save );
  }
  else {
    $obj->{nv} = nvx( $obj->{obj}->PV + 0.0 );
  }
  $obj->{flags} |= VALID_NUM;
}

sub B::Stackobj::Const::load_str {
  my $obj = shift;
  if ( ref( $obj->{obj} ) eq "B::RV" or ($] >= 5.011 and $obj->{obj}->FLAGS & SVf_ROK)) {
    $obj->{sv} = $obj->{obj}->RV;
  }
  else {
    $obj->{sv} = $obj->{obj};
  }
  $obj->{flags} |= VALID_STR;
}

sub B::Stackobj::Const::invalidate { }

#
# Stackobj::Bool
#
;
@B::Stackobj::Bool::ISA = 'B::Stackobj';

sub B::Stackobj::Bool::new {
  my ( $class, $preg ) = @_;
  my $obj = bless {
    type  => T_INT,
    flags => VALID_INT | VALID_NUM,
    iv    => $$preg,
    nv    => $$preg,
    obj   => $preg                       # this holds our ref to the pseudo-reg
  }, $class;
  return $obj;
}

sub B::Stackobj::Bool::write_back {
  my $obj = shift;
  return if $obj->{flags} & VALID_SV;
  $obj->{sv} = "($obj->{iv} ? &PL_sv_yes : &PL_sv_no)";
  $obj->{flags} |= VALID_SV;
}

# XXX Might want to handle as_double/set_double/load_double?

sub B::Stackobj::Bool::invalidate { }

#
# Stackobj::Aelem
#

@B::Stackobj::Aelem::ISA = 'B::Stackobj';

sub B::Stackobj::Aelem::new {
  my ( $class, $av, $ix, $lvalue ) = @_;
  my $sv;
  # pop ix before av
  if ($av eq 'POPs' and $ix eq 'POPi') {
    $sv = "({ int _ix = POPi; _ix >= 0 ? AvARRAY(POPs)[_ix] : *av_fetch((AV*)POPs, _ix, $lvalue); })";
  } elsif ($ix =~ /^-?[\d\.]+$/) {
    $sv = "AvARRAY($av)[$ix]";
  } else {
    $sv = "($ix >= 0 ? AvARRAY($av)[$ix] : *av_fetch((AV*)$av, $ix, $lvalue))";
  }
  # The element is any SV, not a C variable. Its IVX or NVX may not be valid.
  my $obj = bless {
    type  => T_UNKNOWN,
    flags => VALID_INT | VALID_NUM | VALID_SV,
    iv    => "({ SV *_elem = $sv; SvIV(_elem); })",
    nv    => "({ SV *_elem = $sv; SvNV(_elem); })",
    sv    => "$sv",
    lvalue => $lvalue,
  }, $class;
  return $obj;
}

# The element as SV in a C variable
sub B::Stackobj::Aelem::element {
  my ( $class, $sv ) = @_;
  return bless {
    type  => T_UNKNOWN,
    flags => VALID_INT | VALID_NUM | VALID_SV,
    iv    => "SvIV($sv)",
    nv    => "SvNV($sv)",
    sv    => $sv,
    lvalue => 0,
  }, $class;
}

sub B::Stackobj::Aelem::set_int {
  my ( $obj, $expr, $unsigned ) = @_;
  runtime( ( $unsigned ? "sv_setuv" : "sv_setiv" ) . "($obj->{sv}, " . B::Stackobj::int_expr($expr) . ");" );
}

sub B::Stackobj::Aelem::set_double {
  my ( $obj, $expr ) = @_;
  runtime( "sv_setnv($obj->{sv}, " . B::Stackobj::double_expr($expr) . ");" );
}

sub B::Stackobj::Aelem::write_back {
  my $obj = shift;
  $obj->{flags} |= VALID_SV | VALID_INT | VALID_NUM | VALID_STR;
}

sub B::Stackobj::Aelem::invalidate { }

# The element may be any SV, its IVX is no bool
sub B::Stackobj::Aelem::as_bool {
  my $obj = shift;
  return sprintf( "(SvTRUE(%s))", $obj->{sv} );
}

#
# Stackobj::Native
#
# An element of a native array, a static C array of IV or NV which replaces a
# lexical array of numbers, see B::CC/native_analysis. As the element SV on
# the perl stack, it is not a copy: a store before its use is seen.
#
# With $defined, a C expression, the element may be outside of the array.
# Then it is undef: 0 as number, and not typed, so that an assignment
# copies the undef.
#

@B::Stackobj::Native::ISA = 'B::Stackobj';

sub B::Stackobj::Native::new {
  my ( $class, $ctype, $sym, $ix, $lvalue, $defined ) = @_;
  my $elem = defined $ix ? "$sym\[$ix\]" : $sym;    # or a C variable
  my $new  = $ctype eq 'IV' ? "newSViv" : "newSVnv";
  if ( defined $defined ) {
    my $value = "($defined ? $elem : 0)";
    return bless {
      type    => T_UNKNOWN,
      flags   => VALID_INT | VALID_NUM | VALID_SV,
      iv      => $ctype eq 'IV' ? $value : "($defined ? (IV)$elem : 0)",
      nv      => $ctype eq 'IV' ? "($defined ? (NV)$elem : 0.0)" : "($defined ? $elem : 0.0)",
      sv      => "($defined ? sv_2mortal($new($elem)) : &PL_sv_undef)",
      elem    => $value,
      ctype   => $ctype,
      lvalue  => 0,
      defined => $defined,
    }, $class;
  }
  return bless {
    type   => $ctype eq 'IV' ? T_INT : T_NUM,
    flags  => VALID_INT | VALID_NUM,
    iv     => $ctype eq 'IV' ? $elem : "((IV)$elem)",
    nv     => $ctype eq 'IV' ? "((NV)$elem)" : $elem,
    elem   => $elem,
    ctype  => $ctype,
    lvalue => $lvalue,
  }, $class;
}

# A copy of the value as rvalue. The analysis allows only numeric ops as
# users of an lvalue.
sub B::Stackobj::Native::write_back {
  my $obj = shift;
  return if $obj->{defined};    # with its SV
  confess "native array element $obj->{elem} as lvalue SV" if $obj->{lvalue};
  $obj->{sv} = $obj->{ctype} eq 'IV'
    ? "sv_2mortal(newSViv($obj->{elem}))"
    : "sv_2mortal(newSVnv($obj->{elem}))";
  $obj->{flags} |= VALID_SV;
}

# After the store the element is the value of the assignment, an rvalue
sub B::Stackobj::Native::set_int {
  my ( $obj, $expr ) = @_;
  runtime( "$obj->{elem} = ($obj->{ctype})(" . B::Stackobj::int_expr($expr) . ");" );
  $obj->{lvalue} = 0;
}

sub B::Stackobj::Native::set_double {
  my ( $obj, $expr ) = @_;
  runtime( "$obj->{elem} = ($obj->{ctype})(" . B::Stackobj::double_expr($expr) . ");" );
  $obj->{lvalue} = 0;
}

# The analysis proved the value to be a number of the element type
sub B::Stackobj::Native::set_sv {
  my ( $obj, $expr ) = @_;
  runtime( "$obj->{elem} = " . ( $obj->{ctype} eq 'IV' ? "SvIV" : "SvNV" ) . "($expr);" );
  $obj->{lvalue} = 0;
}

sub B::Stackobj::Native::invalidate { }

sub B::Stackobj::Native::as_bool { "($_[0]->{elem} != 0)" }

1;

__END__

=head1 NAME

B::Stackobj - Stack and type annotation helper module for the CC backend

=head1 SYNOPSIS

	use B::Stackobj;

=head1 DESCRIPTION

A simple representation of pp stacks and lexical pads for the B::CC compiler.
All locals and function arguments get type annotated, for all B::CC ops which
can be optimized.

For lexical pads (i.e. my or better our variables) we currently can force the type of
variables according to a magic naming scheme in L<B::CC/load_pad>.

    my $<name>_i;    IV integer
    my $<name>_ir;   IV integer in a pseudo register
    my $<name>_d;    NV double

Future ideas are B<type qualifiers> as attributes

  B<num>, B<int>, B<register>, B<temp>, B<unsigned>, B<ro>

such as in

	our int $i : unsigned : ro;
        our num $d;

Type attributes for sub definitions are not spec'ed yet.
L<Ctypes> attributes and objects should also be recognized, such as
C<c_int> and C<c_double>.

B<my vs our>: Note that only B<our> attributes are resolved at B<compile-time>,
B<my> attributes are resolved at B<run-time>. So the compiler will only see
type attributes for our variables.

See L<B::CC/load_pad> and L<types>.

TODO: Represent on this stack not only PADs,SV,IV,PV,NV,BOOL,Special
and a SV const, but also GV,CV,RV,AV,HV, esp. AELEM and HELEM.
Use B::Stackobj::Const.

=head1 AUTHOR

Malcolm Beattie C<MICB at cpan.org> I<(retired)>,
Reini Urban C<rurban at cpan.org>

=cut

# Local Variables:
#   mode: cperl
#   cperl-indent-level: 2
#   fill-column: 78
# End:
# vim: expandtab shiftwidth=2:
