# TODO

Open items of the `agentzh-port` branch, for 1.58_04. The older wishlist is
in `Todo`, the hostile blocks of the agentzh corpus in `t/agentzh/TODO`.

Tests run only with the perls without LTO: `perl5.44.0-nt-nolto` and
`cperl5.32.0d-nt-nolto@fe455e15` here (`perl5.44.0-nt` and
`cperl5.32.0-nt.old` on the first machine).

## Helper scripts (`dev/`, untracked)

Copied from `/var/tmp/bcc` of the first machine, not in git and not in the
MANIFEST. They build in `/var/tmp/bcc`. The perls are `$CPERL` and
`$PERL544`, with the two perls above as default. Unset `CI` for all tests.

- `azb.sh <544|544b|c532|c532b|c532d> [cmd]`: rsync the repo into the build
  dir `az<name>` and make. One build dir per perl, never share a blib.
- `sy.sh [dirs]`: copy `lib/B/{C,CC,Bytecode,Stackobj,Bblock}.pm` into the
  lib and blib/lib of the build dirs.
- `rr.sh <544|c532> <opt> 'prog'` (B::C), `rc.sh` (B::CC), `rb.sh
  <544|c532> 'prog'` (Bytecode): compile and run a one-liner, compare with
  perl. `RRS=<suffix>` selects another build dir. Only the first lines are compared.
- `ct1.sh <test> [opt]` (B::C -O3), `ctc.sh <test>` (B::CC -O2): compile
  one v5.32c core test, show the lines which are not ok. `CTD=<dir>`,
  `CT_LINES=n`. `ctcbt.sh <test>`: as `ctc.sh` in `azc532d`, with a gdb
  backtrace on a crash, `BT=n` frames. Output in `/tmp/ct1_*`, `/tmp/ctc_*`.
- `reg.sh <544|c532> t/x.t ...`: one summary line per test of the dist.
- `core.sh <builddir> <list>`: run a list of compiled core tests, with
  `CDIR=CC-COMPILED`, `SUM=<summary>`, `LOGD=<logdir>`. Resumable. It
  edits the known_errors file of the build dir, so start with one which
  has only the COMPAT and SKIP entries.
- `aztodo.pl <log> <tag>`, `azt.sh`, `azcls*.sh`, `cls*.sh`, `clstodo.pl`:
  the agentzh corpus runs and their TODO list.
- `bench.sh`, `ccrun.sh`, `ct.sh`, `mk.sh`, `reg1.sh`: older variants.
- `dev/core/`: `allCC2.txt` the ordered list of the 546 core tests,
  `sumCC.txt` the first full CC run, `failCC.txt` its 160 failures,
  `sumCC4.txt` the unfinished rerun of them (41 done, 15 pass, at
  `f5d89147`), `failC2.txt` and `sumC2.txt` the last B::C rerun.

## Core tests, cperl 5.32 (`t/CORE/v5.32c`)

### B::CC -O2 (`CC-COMPILED`)

First full run: 386 of 546 pass. The 160 failures are rerun with the fixes
since then.

- [ ] Finish the rerun of the 160 failures, and write
      `CC-COMPILED/known_errors_cperl.txt` from it, with a reason for each
      entry. The committed file is from the first run and lists tests which
      pass now.
- [x] `t/cc.t`, `t/cc_o2.t` (108 each) and `t/cc_infer.t` (19) pass with
      cperl fe455e15 and with 5.44. cperl needed a fix: its native ops
      (`int_multiply`, ..., in unrolled loops) were called as stackless ops.
- [ ] Large integers: `opbasic/arith`, `opbasic/cmp`, `op/64bitint`. CC
      compares and adds as doubles, and counts typed ints wrapping:
      `18446744073709551615 <=> 18446744073709551614` and `++` at IV_MAX are
      wrong. Decide: keep as documented deviation, or call the perl ops for
      untyped values.
- [ ] `goto LABEL`: `op/goto` crashes in `S_dofindlabel`, `comp/decl` dies
      with "Can't find label". The op tree of the sub is not saved, only
      the executed ops.
- [x] `op/alarm`: passes 5 of 5 since 6c6736e1, signals are checked after
      the inlined `and`, `or` and `unstack`. Now also after `nextstate`
      and `cond_expr`, for `op/sigsystem`.
- [x] Pass now: `mro/c3_with_overload`, `mro/overload_c3`,
      `mro/overload_dfs`, `mro/vulcan_c3`, `op/coretypes` (the `@ISA` of
      all packages is saved), `mro/pkg_gen` (GvREFCNT), `op/repeat` and
      `op/sub_lval` (set magic of an inlined op-assign),
      `op/tie_fetch_count` (`PP_PREINC`), `op/sigsystem`, `uni/normalize`
      compiles (ASCII function names; 12078 `NAME_HEK` of a sub stays),
      `op/hash` (a package `Class` was taken for one of the compiler).
- [ ] `op/universal` 78-80: `UNIVERSAL::can(*STDOUT, "turn")` with `sub
      IO::Handle::turn {}` fails after `ok UNIVERSAL::can(23, "can")` of
      test.pl, lines 116-121. Not reproduced without test.pl.
- [ ] `op/gv` 280, 281 "gv_downgrade". `op/method` 175, 198: cperl static
      XS method call with `local *name` and after `delete $Class::{name}`
      (the other 9 are fixed: the class of a method call was created).
- [ ] A lexical kept in a C variable is written back only before a call.
      Magic runs perl code without one: `my $n; sub FETCH { $n++ }`,
      `$n = 0; ++$tied; print $n` prints 0. At all levels.
- [ ] `op/die_keeperr` 8-18: "(in cleanup)" warning of a die in DESTROY is
      missing.
- [ ] `comp/fold` 10, 30: missing warn hook, `1 + undef_constant` outside
      of the warnings scope.
- [ ] `op/caller` 14, 25: deleted subroutine name, `main::foo@`.
- [ ] `op/kvaslice` 10, 12, 13, 28, 29 and `op/kvhslice`: warning "better
      written as" and wrong counts.
- [ ] `op/hashassign` 219-222.
- [ ] `comp/parser` 222: line number inside `qq/<newline>${...}/`.
- [ ] `op/sub` 62 "simple sub stored as CV in stash", and one more.
- [ ] `op/sort` 153 "sort sub refcnt", and 3 more.
- [ ] `op/bless` 110, 121.
- [ ] `op/switch`: crash in `pp_leavegiven`.
- [ ] `uni/class`: crash in `sv_setsv_flags`, a user-defined property sub
      called from the regex compiler.
- [ ] `op/method-combinations`: "disallowed key 'overlay' in the restricted
      hash %B::" while compiling. COMPAT with B::C.
- [ ] Overloaded operands: the inlined arithmetic ignores overloading.
- [ ] Not looked at yet, from the first run: `op/eval` (signal),
      `op/taint`, `op/utftaint`, `mro/basic_utf8`, `lib/inline`,
      `lib/locale`, `lib/perl5db`, `lib/overload`, `uni/normalize` (stray
      `\311` in the C code), `uni/fold`, `lib/Internals`, `lib/Symbol`,
      `lib/integer`, `lib/overloading`, `op/attrs`, `op/gmagic`,
      `op/inccode`, `op/incfilter`, `op/infnan`, `op/lvref`, `op/magic`,
      `op/leaky-magic`, `op/method`, `op/multi`, `op/class`,
      `comp/require`, `op/hash`, and the rest of the TESTS and PLAN
      groups. (`op/classnative` and `op/extern` pass since b0c16c31.)
- [ ] The background runs stopped twice before the end of their list. Find
      out why, or resume them.

### B::C -O3 (`C-COMPILED`)

`known_errors_cperl.txt` has 17 entries, 15 of them COMPAT: full run with
`cperl5.32.0d-nt-nolto@fe455e15`, and reruns of the fixed tests. 529 of
546 pass.

- [x] `lib/inline` and `op/symbolcache` pass: the stash entry of a sub is
      the SV of its calling ops, and `CvINLINE` is saved.
- [ ] `re/overload` 86: `m{^(??{ $x_var })$}` with an `overload::constant
      qr` handler and a concat overload which rewrites the pattern to
      `$y_var`. B::C compiles the new string at init, where the block sees
      the global `$y_var`, not the lexical. It needs the regcomp at the
      first run of the match, in its sub. Both perls.
- [x] `op/write` 578 is COMPAT: a leak test, a static FORMAT is not freed.
- [x] `comp/form_scope` passes.
- [x] `lib/DB` 13, 24 are COMPAT: they compare `$0`, the binary, with the
      source file of `caller`.
- [x] `re/pat_advanced` runs: the charnames hints of the statement are
      restored for a pattern with `\N{name}` compiled at init. 800 and 801
      stay: the handler EVIL counts its calls, and is called again at init.
- [x] `op/leaky-magic` and `op/magic` pass: B::C does not load Errno
      anymore, only a program which uses `%!` has it.
- [ ] `uni/greek`, `uni/latin2` are COMPAT for now: `use encoding`, cperl
      only. The patterns are compiled at init without `PL_lex_encoding`
      and the hints of their cop. To fix it: an XS accessor for
      `PL_lex_encoding`, `Encode::find_encoding` in init2, and the regcomp
      of these patterns there with their cop as `PL_curcop`.
- [x] cperl ffi: `op/classnative`, `op/extern`, `op/externmini` pass
      (10e94c5a, db2198db, b0c16c31). `:nativeconv()` is not saved.
- [x] `op/universal` and `op/method` pass with cperl fe455e15.

### Bytecode

- [ ] Run the core tests with the Bytecode backend, and fix what shows up.

## Core tests, perl 5.44 (`t/CORE/v5.44`)

- [ ] Full run of `C-COMPILED`, fix the failures, write `known_errors`.
- [ ] Full run of `CC-COMPILED`, same.
- [ ] Bytecode, same.

## agentzh port

- [ ] Continue the port topic by topic, Bytecode first, then C.
- [ ] Rerun `t/agentzh/c.t` with both perls and update `t/agentzh/TODO`.
- [ ] `t/agentzh/bytecode.t`: 144 TODO blocks fail with 5.44, 133 with
      cperl.
- [ ] To clear with Yichun: the cperl breakage in his fork, the license
      lines, the ByteLoader format version, the git history.

## ByteLoader

- [ ] Bump the bytecode format version: there are new instructions since
      1.58_03.

## B::CC

- [ ] `-O1`, `-ffreetmps-each-bblock`: still delays FREETMPS to the end of
      the basic block, so an object held by a temp is destroyed late
      there. `-O2` was fixed.
- [ ] The global `dJMPENV;` printed by `C.pm` is unused since the per-eval
      JMPENV.
- [ ] `%need_curcop` is redundant: `doop` always writes `PL_curcop`.
- [ ] `O.pm`: STDOUT layers set in BEGIN are lost with `-q` and `-qq`.

## Before the release

- [ ] Rerun `t/programs.t`, `t/bytecode.t` and `t/agentzh/bytecode.t` with
      both perls after the last batches.
- [ ] Benchmarks with the LTO perls, at a load below 2. Check that the
      FREETMPS, division and modulo changes of CC cost nothing measurable.
- [ ] README: report the benchmarks. Tables without the `-nt-lto` suffix,
      without the threaded perl, without empty cells.
- [ ] Blog post, with the credit to Stalin for the flow analysis.
