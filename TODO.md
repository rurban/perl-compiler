# TODO

Open items of the `agentzh-port` branch, for 1.58_04. The older wishlist is
in `Todo`. The blocks of the agentzh corpus are `t/TESTS` 109-395, the
hostile ones are the TODO lists of `t/bytecode.t` and of
`todo_tests_default` in `t/TestBC.pm`.

Tests run only with the perls without LTO: `perl5.44.0-nt-nolto` and
`cperl5.32.0d-nt-nolto@fe455e15` here (`perl5.44.0-nt` and
`cperl5.32.0-nt.old` on the first machine).

## Helper scripts (`dev/`, untracked)

Copied from `/var/tmp/bcc` of the first machine, not in git and not in the
MANIFEST. They build in `/var/tmp/bcc`. The perls are `$CPERL` and
`$PERL544`, with the two perls above as default. Unset `CI` for all tests.

- `azb.sh <544|544b|c532|c532b|c532d> [cmd]`: rsync the repo into the build
  dir `az<name>` and make. One build dir per perl, never share a blib.
  After a change of `Makefile.PL` remove the `Makefile` of the dir first:
  `B::C::Config` with the gcc flags is only written by `Makefile.PL`.
- `azc.sh [544|c532]`: the same for `az544c` and `azc532c`, with their
  own small `t/CORE/<version>` (16 MB), for harness runs while the b dirs
  are in use. `azlto.sh`: `544ntlto` and `c532ntlto` for the benchmarks.
- Every run in a unit or scope with a memory limit and without swap:
  `systemd-run --user --unit=bcc-x --collect --quiet -p MemoryMax=2G
  -p MemorySwapMax=0 -p OOMPolicy=continue script`. `rcf.sh <544|c532>
  <C|CC> <opt> <file>` is `rcn.sh` for the program of a file in such a
  scope. `memct.sh <core test>`, `memcc.sh <name>`: the RSS of cc1 and as
  every second.
- `corpall.sh`: the blocks 109-395 with the drivers of `t/TESTS` but
  `c.t` and `c_o3.t`; `corp2.sh`: the ones which failed there again, in
  the c dirs. `vfix.sh`, `txrel2.sh`, `bcz.sh`: the checks of a batch,
  all dist tests, all core tests with Bytecode. `bench2.sh`: the
  benchmarks of the README with the LTO perls.
- `sy.sh [dirs]`: copy `lib/B/{C,CC,Bytecode,Stackobj,Bblock}.pm` into the
  lib and blib/lib of the build dirs.
- `rr.sh <544|c532> <opt> 'prog'` (B::C), `rc.sh` (B::CC), `rb.sh
  <544|c532> 'prog'` (Bytecode): compile and run a one-liner, compare with
  perl. `RRS=<suffix>` selects another build dir. Only the first lines are compared.
- `ct1.sh <test> [opt]` (B::C -O3), `ctc.sh <test>` (B::CC -O2): compile
  one v5.32c core test, show the lines which are not ok. `CTD=<dir>`,
  `CT_LINES=n`. `ctcbt.sh <test>`: as `ctc.sh` in `azc532d`, with a gdb
  backtrace on a crash, `BT=n` frames. Output in `/tmp/ct1_*`, `/tmp/ctc_*`.
- `rcn.sh <544|c532> <C|CC> <opt> 'prog'`: as `rr.sh` and `rc.sh`, but
  without `-qq`, as perlcc and the core tests compile, and all lines are
  compared. With `-q` and `-qq` O.pm closes and reopens STDOUT: its layers
  of `use open` and its `$-` (no top-of-form) differ from a real run.
- `ctg.sh <test>`: `ctc.sh`, then a gdb backtrace of the binary. `ctc.sh`
  compiles with `CT_TAINT=-T` for the tests with `-T` on the `#!` line.
- `hunk.pl <diff> <n,n,...>`: the given hunks of a one-file `git diff -U1`,
  for `git apply -p0 --cached --recount`, to commit the fixes one by one.
- `reg.sh <544|c532> t/x.t ...`: one summary line per test of the dist.
- `core.sh <builddir> <list>`: run a list of compiled core tests, with
  `CDIR=CC-COMPILED`, `SUM=<summary>`, `LOGD=<logdir>`, `TMO=<seconds>`,
  and for 5.44 `V=v5.44 COREPERL=<perl>`. Resumable. It edits the
  known_errors file of the build dir, so start with one which has only the
  COMPAT and SKIP entries. `azb.sh` copies the one of the repo over it:
  save it before the next sync. Keep the lists in `/var/tmp/bcc`, `/tmp`
  is cleared with a reboot. Run it in `systemd-run --user --scope -p
  MemoryMax=8G -p OOMPolicy=continue`, 2 jobs for CC, 3 for C. Do not
  export these variables in the shell: `ct1.sh` and `ctc.sh` read `V` and
  `COREPERL` too.
- `azx.sh <544x|c532x>`: as `azb.sh` for the light dirs `az544x` and
  `azc532x`, whose `t/CORE` is a link to the one of the b dir: rsync
  without it, and make. `bcchk.sh`: both, and `t/bytecode.t` with both
  perls.
- `ccfull.sh`, `bcfull.sh`: the full `CC-COMPILED` and `BC-COMPILED` runs
  of both perls with `core.sh`, 2 jobs; `bcz.sh`: all core tests but
  `re/uniprops` with `corebc.pl` in the x dirs, 12 minutes per perl;
  `corpus.sh [tests]`: `t/bytecode.t`, `t/c.t` and `t/c_o3.t` with
  `BC_CORPUS=1` and both perls in the x dirs, 20 minutes per C test.
  Start them as `systemd-run --user --unit=NAME --collect`, a job of the
  shell is killed with it.
- `corebc.pl <builddir> <perl> <vdir> <list> <summary>`: the core tests
  with B::Bytecode and ByteLoader, one PASS or FAIL line per test, with
  "(perl too)" if it fails the same way uncompiled. Resumable. Run it with
  a perl which has TAP::Parser, as `perl5.44.0-nt-nolto`. `rb.sh` reads
  `RRS` as `rr.sh`.
- `todolist.pl <log>...`, `todosplit.pl <log perl5> <log cperl>`: the TODO
  lists of the blocks above 108 from the logs of `tx.sh`.
  `blocks.pl N... > file`: some blocks of `t/TESTS` with their numbers,
  as the argument of `t/c.t`, `t/c_o3.t` or `t/bytecode.t`.
- `ccfull2.sh`: the full `CC-COMPILED` runs with the last commit, cperl
  first, into `/var/tmp/bcc/coreCC9` and `coreCC544g`, as unit
  `bcc-ccfull2`. Resumable, start it again after a reboot.
  `mods.sh`: `t/modules.t` and `t/issue206.t` alone in the b dirs.
  `ctc2.sh`, `cc7.sh`, `cc8.sh`: reruns of single tests and of failures.
  A dir with `.git` (`az544`, `az544b`, `azc532`, `azc532x`) runs the
  blocks 109-395 with `t/c.t` and `t/c_o3.t`, the others need
  `BC_CORPUS=1`. Never two `ctc.sh` of the same test at once: both write
  `/tmp/ctc_<test>.c`.
  `azcls*.sh`, `cls*.sh`, `clstodo.pl`: older corpus runs.
- `bench.sh`, `ccrun.sh`, `ct.sh`, `mk.sh`, `reg1.sh`: older variants.
- `dev/core/`: `allCC2.txt` the ordered list of the 546 core tests,
  `sumCC.txt` the first full CC run, `failCC.txt` its 160 failures,
  `sumCC4.txt` the unfinished rerun of them (41 done, 15 pass, at
  `f5d89147`), `failC2.txt` and `sumC2.txt` the last B::C rerun.

## Core tests, cperl 5.32 (`t/CORE/v5.32c`)

### B::CC -O2 (`CC-COMPILED`)

`known_errors_cperl.txt` has 19 entries, 17 of them COMPAT: 527 of 546
pass, `re/overload` 86 and `re/pat_advanced` 800, 801 fail. Confirmed by
a full run of the 546 with ca71d691 and the DEBUGGING cperl
(`/var/tmp/bcc/coreCC9/sum.txt`): nothing else fails. The full run
before it, with e407189d, had 18 failures.
The first full run, 386, was with a cperl without DEBUGGING on the first
machine: it did not see the assertions.

- [x] Rerun of the failures, `CC-COMPILED/known_errors_cperl.txt` written
      from it: 12 SIG, 12 PLAN, 16 TESTS, 3 EXIT, 1 BC. 3 jobs in 5G killed
      16 compiles: 2 jobs with 8G and `TMO=2400` for `re/pat`, `uni/stash`.
- [x] A reason for each entry: all 19 have one.
- [x] One full run with all commits: 9 tests failed which were not listed.
      Fixed: `op/while`, `re/regexp_unicode_prop` (redo entered the loop
      body again), `op/sigdispatch` (`1 while 1` did not end the
      compiler), `re/pat_rt_report` (charnames handler called in init).
- [x] `comp/form_scope`: passes with both perls. A format returns the op
      after its write, and the root of a cloned format has no kids.
- [x] `op/write`: SEGV in `pp_rv2gv` of pp_main after 388 tests, also with
      666725a3. Passes but the leak test 578: COMPAT.
- [x] `op/vec` 44, 46 "large offset: bytes=2 biglog2=63", also with
      f5d89147. Passes in the full run.
- [x] `op/loopctl`: `eval { last $label }` left the first loop of the
      function, `pp_last` did not know the UNOP.
- [x] `re/pat` 39 "yz matches /y/o (or not)". Passes in the full run.
- [x] `t/cc.t`, `t/cc_o2.t` (108 each) and `t/cc_infer.t` (19) pass with
      cperl fe455e15 and with 5.44. cperl needed a fix: its native ops
      (`int_multiply`, ..., in unrolled loops) were called as stackless ops.
- [x] Large integers and overloading: decided "sound by default, a run-time
      check where an operand is not unboxed". `+ - * / %`, the numeric
      comparisons and `<=>` check an operand which is not known to be a
      number at run-time (`bc_num`): plain IV/NV are computed in C as the
      perl op does it, everything else calls the perl op. The shifts, the
      ops of `use integer`, the string comparisons and `cmp` call the perl
      op for a reference. Unboxed C numbers only for typed lexicals,
      numeric constants and pending results of such ops, for `+ - * /`
      with a double. `-ftype-infer` follows it. See B::CC/Arithmetic.
- [ ] After that: typed `int` lexicals still wrap as with `use integer`
      (`++` at IV_MAX). A lexical with `int` and `num` values is a `num`,
      but `$sum - $y` of two such lexicals is not inferred as `num`: the
      inference would need the types of the lexicals, a second pass.
- [ ] The cost of the run-time checks. First numbers, 5.44 without LTO on
      the loaded machine, 20e6 iterations (`/var/tmp/bcc/bench`):
      `$x += $v * $dt; $v -= $x * $dt` with inferred nums: 0.25s as before
      (perl 1.80s). The same untyped (the lexicals passed to printf, whose
      args are lvalues): 0.96s, before 0.36s unsound. `$s += $i * 2 % 7;
      $s -= 3 if $s > 1000` at `-O2`: 0.56s, before 0.25s as doubles (perl
      2.07s): integers are not inferred anymore, they may overflow.
      Done (02dcf8e3): the result SV of a checked op is a C variable, not
      on the perl stack; the typed lexicals are written back and loaded
      again only in the branch of the perl op.
      Ideas: a range analysis for `int` (loop counters, small constants);
      the left operand of `op=` from its lexical, not from the perl stack;
      a lexical used as lvalue arg of printf or a sub is still typed, when
      it is written back before and loaded after.
- [x] `goto LABEL`: the optrees of all subs are saved completely.
      `comp/decl`, `op/lvref`, `op/rt119311`, `op/sort`, `uni/fold` pass.
- [x] `op/goto` 12: `goto NOWHERE` recursed endlessly in `S_dofindlabel`:
      rv2gv was its own kid, a hack for 5.6.
- [x] `op/goto` with cperl: 98 "tied arg returning sub ref" (Can't find
      label 1): `goto $sub` was called without PUTBACK, Opcodes flags
      goto as an op without args. The same for `next $label`, which also
      needs a sub without C iterations. And an abort at the end in the
      `leavesub` of the sub `bar`, after its `eval "goto $x"` had run the
      rest of the program: `PP_EVAL` returns NULL then. Left: a warning
      of the DEBUGGING run loop, previous op null failed to extend arg
      stack, at line 546.
- [x] `op/dbm`, `op/coreamp`: an assertion of `pp_leavesub`. `require` in
      a sub called via `call_sv` (TIEHASH of DB_File) ran the rest of
      its callers in the run loop of docatch. As an eval now (`PP_EVAL`).
      And Cwd was not booted for the XSUBs of File::Spec::Unix (C too).
- [x] `lib/fields`: the init of a `:const` field. `lib/inline` 73:
      `PL_curcop` in a branch of `?:`, see B::CC below. `op/sort` passes.
- [x] `lib/unroll`: 22 tests count the `enteriter` ops of a sub with B. A
      CC sub has only its fake op: COMPAT.
- [x] `lib/DB`: the package DB was skipped as the one of the debugger,
      DB.pm defines `&DB::DB` too. Only the COMPAT tests 13, 24 fail.
      `op/write` 578 is the leak test of a static format: COMPAT as with
      5.44.
- [x] `op/ref` ran 252 of 254 tests: the DESTROY of `$obj = "foo";
      $string = "";` came a statement late with -O1 and -O2, no FREETMPS
      after a statement which only stores. sv_setsv mortalizes the
      referent.
- [x] `op/signatures` timed out after 50 minutes: gcc -O2 with 508
      setjmps of `PP_EVAL` in pp_main. A function now, 4 minutes.
- [x] `re/pat_advanced`, `uni/class` crashed at startup: the string of a
      constant with a static hek was set after the regexes were compiled,
      which call a user-defined property sub (C.pm).
- [x] `op/alarm`: passes 5 of 5 since 6c6736e1, signals are checked after
      the inlined `and`, `or` and `unstack`. Now also after `nextstate`
      and `cond_expr`, for `op/sigsystem`.
- [x] Pass now: `mro/c3_with_overload`, `mro/overload_c3`,
      `mro/overload_dfs`, `mro/vulcan_c3`, `op/coretypes` (the `@ISA` of
      all packages is saved), `mro/pkg_gen` (GvREFCNT), `op/repeat` and
      `op/sub_lval` (set magic of an inlined op-assign),
      `op/tie_fetch_count` (`PP_PREINC`), `op/sigsystem`, `uni/normalize`
      compiles (ASCII function names; 12078 `NAME_HEK` of a sub: the
      analyses made the glob of a CvNAMED sub, fixed),
      `op/hash` (a package `Class` was taken for one of the compiler).
- [x] `op/universal` 78-80: `UNIVERSAL::can(*STDOUT, "turn")` with `sub
      IO::Handle::turn {}` fails after `ok UNIVERSAL::can(23, "can")` of
      test.pl, lines 116-121. Not reproduced without test.pl. Passes in
      the full run.
- [x] `op/gv` 280, 282 "gv_downgrade": a proxy constant of a package
      which CC includes late was upgraded to a glob.
- [x] `op/method` 175, 198: cperl static XS method call with `local
      *name` and after `delete $Class::{name}` (the other 9 are fixed:
      the class of a method call was created). Passes with 00dbb788.
- [x] A lexical kept in a C variable is written back only before a call.
      Magic runs perl code without one: `my $n; sub FETCH { $n++ }`,
      `$n = 0; ++$tied; print $n` printed 0. At all levels. Now an untyped
      lexical which other code sees (captured, referenced, tied) has no
      pending store and no cached value (`SHARED`, `t/cc_infer.t` 20).
- [x] `comp/parser` 222: line number inside `qq/<newline>${...}/`. caller
      finds the nulled nextstate of the inner block by the kids and
      siblings of the statement (`closest_cop`): only the ops which are
      run were saved. Now the whole optree, as with a `goto LABEL`.
- [x] `op/sort`: aborted (signal 134), before: 153 "sort sub refcnt".
      Passes in the harness with `b12ea035`.
- [x] `op/switch`: given/when is compiled, `enterwhen`, `leavewhen`,
      `break` and `continue` jump.
- [x] Fixed with the 5.44 run, also for cperl: the replacement code of
      `s///e` run by the run loop, formats (return of the op after the
      write, clones, top-of-form), the std handles and layers of BEGIN
      blocks (Test2 printed nothing), `BEGIN { $_ = ... }`, `no
      overloading` with an inlined stringify, `use integer` truncating a
      double lexical, warnings for `+=` on undef and at joins, `aelem` and
      `my $x->{k}` vivification, `eval ''` with a die caught inside,
      `last $label`, the leaveloop compiled twice, `-T` (the taint macro),
      a comparison assigned as 0, the main file for subs in packages of
      the compiler (`sub IO::Handle::self`).
- [x] `uni/class`: crash in `sv_setsv_flags`, a user-defined property sub
      called from the regex compiler. See `re/pat_advanced` above.
- [ ] `op/method-combinations`: "disallowed key 'overlay' in the restricted
      hash %B::" while compiling. COMPAT with B::C.
- [x] Overloaded operands: the inlined arithmetic and comparisons call
      the perl op for a reference. The ops with one operand are pp calls,
      `++` of an untyped scalar is `sv_inc`.
- [x] Pass now, without a look: `op/hashassign`, `op/sub`, `op/bless`,
      `op/caller`, `op/kvaslice`, `op/kvhslice`, `op/die_keeperr`,
      `comp/fold`, `mro/basic_utf8`, `lib/perl5db` (COMPAT), `lib/Internals`,
      `op/attrs`, `op/gmagic`, `op/inccode`, `op/incfilter`, `op/magic`,
      `op/leaky-magic`, `op/multi`, `op/class`, `op/classnative`,
      `op/extern`, `comp/require` (COMPAT).
- [x] The background runs stopped before the end of their list: a core
      test signals its process group, and a memory kill ended the whole
      scope. `dev/core.sh` runs each test with `timeout`, the runs are in
      a `systemd-run --scope` with `OOMPolicy=continue`.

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

First run of the 546 tests with `dev/corebc.pl`, cperl fe455e15: 335 pass.
With the fixes 528, with `v5.32c/BC-COMPILED/known_errors_cperl.txt`: 16
COMPAT, each with its failing tests or message, and no known error.
The 536 of `/var/tmp/bcc/bczc.list` with `dev/corebc.pl`: 520 pass, the
530 of 5.44: 515.
The links of `BC-COMPILED` go to `C-COMPILED/template.pl`, which compiles
`test.t` to `test_bc.plc` and runs it with `t/CORE/lib/run_bytecode.pl`.

- [x] "Upgrading shift BASEOP to COP": every sub with `my $x = shift`
      crashed with a DEBUGGING perl and Opcodes. `t/bytecode.t` 10 and 26.
- [x] Unicode names of globs and stashes, unicode hash keys
      (`hv_store_utf8`), utf8 shared hash key strings.
- [x] `use base 'Class'` with a class of the compiled file: "Base class
      package is empty". The packages named in a BEGIN block are saved
      before it is run again.
- [x] The sub of a required file called by the program was a copy, with its
      own closed over lexicals: `skip` of test.pl counted on its own, "ok 1
      # skip" after "ok 42", for 37 tests. And its outside is the freed CV
      of the file: the compiler crashed with 5.44.
- [x] Crashes: a regex code block (`op_targ` of a nulled op), `s/[^[:print:]]/./g`
      (the op flags as regex extflags), the stash freed before its objects
      (`S_curse`), a readonly weak reference, cperl multi subs and hash
      fields, `goto ""`, a glob after `undef *glob`, a constant closure.
- [x] `&PI`, the call of a constant sub which is not inlined.
- [x] `BEGIN { *is = *main::is }`, `BEGIN { eval "use Errno" }`, `#line 3
      warn.t` in the main program.
- [x] The lexical hints hash of the cops (`cop_hints_store`): `use less`,
      `no overloading`, `(caller)[10]`.
- [x] Run-time patterns with literal code blocks, utf8 patterns
      (`pregcomp_utf8`), `m?pat?` with `reset`, `${^PREMATCH}`,
      `${^GLOBAL_PHASE}` and the other magical `${^NAME}`.
- [x] `package kapow;` alone: the stash was named `main::kapow`.
- [x] `$^N`, `$^W`, `$^I` and the other control character variables keep
      their magic; `__DATA__` of a package; `BEGIN { $INC{"Foo.pm"} = 1 }
      use Foo;` (`inc_store`).
- [x] cperl: the script table is loaded before the program (`ucd_scripts`),
      for `bless {}, "Name"` with a unicode name [cperl #491].
- [x] The weak reference of a format to its glob: `op/write`,
      `comp/form_scope` (panic: del_backref).
- [x] The tied `%!`, `%+` and `%-`; the hints of compile-time for a BEGIN
      block which is run again (`use utf8` leaked into the run-time before:
      `re/subst` 112, `op/lc` 133).
- [x] Patterns are compiled as at compile-time: `\N{name}` of `m'...'` with
      the charnames handler of the statement, at the end of the bytecode
      (`pregcomp_hh`); a user-defined property `\p{IsMine}` in the package
      of the pattern (`pregcomp_stash`, `uni/class` passes); `op_reflags`
      keeps the flags of the optimizer (SEGV in `re_intuit_start`). Globs
      and stashes with a NUL in the name (`gv_stashpvn`). `re/pat_advanced`
      fails only 800, the handler with a state, as with B::C.
- [x] The lexical of `my $x; BEGIN { require Foo; $x = ... }` was freed
      with the BEGIN block, when it ran again at load-time: its reference
      was not counted (`count_begin_refs`). The main program had any other
      SV there, depending on the hash seed of the compiler: `io/layers`
      crashed with 5 of 8 seeds, `re/regexp` died with Bizarre copy,
      `op/caller` with Attempt to free unreferenced scalar,
      `uni/normalize` failed 12078.
- [x] Handles and files: an in-memory handle of a BEGIN block
      (`xio_scalar`, it was STDOUT: `lib/overload`), `IoFLAGS` as number
      (every handle was `IOf_UNTAINT`), an empty `__DATA__` section
      (`op/tie_fetch_count`), `PerlIO/encoding.pm` taken as a file of the
      program (`io/layers`: Unknown PerlIO layer "encoding"), file globs
      with `'` or `::` in the name of a `#line` directive and names of
      more than 128 bytes (`comp/parser` 175).
- [x] A pattern with a NUL (`op/split`), the taint magic of a value of a
      BEGIN block (`op/taint`), the utf8 name of a lexical sub
      (`op/lexsub` 78, 142), `$^H` at run-time (`main_hints`,
      `lib/vmsish`), `@ISA` of compile-time in `PL_isarev` (`isa_changed`).
- [x] A BEGIN block which is run again sees the subs of its file defined
      after it as stubs, filled with their bodies after it ran
      (`begin_stub`): `re/qr_gc`, `BEGIN { require './test.pl'; undef
      &Regexp::DESTROY }` removed the sub of the program. The stubs
      named `Is...` and `In...` are filled before a pattern with `\p{}`.
- [x] cperl: the call checker of a macro (`xcv_macro`, `comp/macro` 50,
      52), the inline cache of a sub (`xcv_inline`: `lib/inline` 49, 50,
      `comp/form_scope` 13), `op_rettype` (`op/type-origin` 22), the
      scripts of the unicode identifiers (`%utf8::SCRIPTS`, `op/lexsub`
      100), Opcodes with a `CORE::GLOBAL::require` of the program
      (`op/override`).
- [x] `sub utf8::valid :lvalue;` for an XSUB (`gp_cv_attrs`,
      `op/sub_lval` 136); a glob copy in a scalar or constant (`gv_copyx`,
      `gv_newx`: `op/gv` 267 and crashes); `%^H` for a BEGIN block
      without a pragma before it (`uni/write`).
- [x] The 2 known errors of `BC-COMPILED`, with both perls. They still
      fail with C and CC, which need the same in `C.xs`.
  - `re/overload` 86: a `(??{ })` pattern rewritten by `overload::constant
    qr` and a concat overload. Its code block was compiled again at
    load-time, outside of the scope of its lexicals. The regex compiler
    had parsed it again in an eval, into a qr object with a closure:
    this object is saved with the ops of its blocks and the closure
    (`pregcomp_arg`, `pregcomp_expr`), the pattern is compiled from it.
    Also for `BEGIN { $re = qr/(?{ })/ }`.
  - `re/pat_advanced` 800: a charnames handler with a state was called
    again at load-time for `m'\N{EVIL}'`. `ByteLoader.xs` has a
    compile-time side now, which records the results of the handler
    for each regexp (hooks for the check of the pattern ops, the free
    of an op and `pp_entersub`): the pattern is compiled with them, and
    shows its source (`pregcomp_src`).
- [ ] `bless {}, "class"` with a unicode name crashes cperl itself
      (perl11/cperl#491): `uni/bless`, `op/pos`, `op/lc`, `mro/*_utf8`.
- [x] A known_errors list and a `BC-COMPILED` directory with the template.
- [x] The call checker magic of a sub is not saved, nor the method cache
      of a glob.

## Core tests, perl 5.44 (`t/CORE/v5.44`)

- [x] Full run of `C-COMPILED` with `perl5.44.0-nt-nolto`: 514 of 540 pass,
      `known_errors.txt` has 26 entries, 24 of them COMPAT (before: 137).
      Fixed from it: `op/gv`, `comp/parser` (sub declarations as stash
      scalars), `op/method` (the stash `main::::`), `op/const-optree`
      (`CvMETHOD_on`).
- [x] `lib/overload`: tests out of sequence, found 5216 but expected 5215.
      An in-memory handle opened in a BEGIN block was restored as STDOUT,
      as every handle without fd: the readline from it set the error flag
      of STDOUT, and `print length $o, "\n"` stopped after the integer. It
      is opened again on the rest of its text (C, CC and Bytecode).
- [x] `op/coresubs` 3, 5, 11, 186, 901: inlinability of `CORE::__CLASS__`
      and `CORE::__FILE__`. `local *B::OP::pushname = sub { }` of the test
      was called only for the ops of class B::OP, all tests compared two
      short lists. The B classes were not in `PL_isarev` of B::OP:
      `mro_isa_changed_in` was only emitted for a class with HvAMAGIC,
      which is off again for a class whose objects the compiler compared.
      Now for every saved `@ISA`.
- [x] `re/qr_gc`: the compiler made a Regexp object with every sub, which
      a `Regexp::DESTROY` of the program counted.
- [ ] `re/overload` 86 and `re/pat_advanced` 800, 801: as with cperl.
- [x] The 12 tests of `t/class` are linked into the three COMPILED dirs,
      552 tests each now: 12 pass with C -O3, CC -O2 and Bytecode. They
      found incomplete classes with CC and a lost `@ISA` with Bytecode
      (`class/gh22169`).
- [x] Full run of `CC-COMPILED` with `f203c2fa`
      (`/var/tmp/bcc/coreCC544g/sum.txt`): all 540 as `known_errors.txt`
      has them, 24 COMPAT, `re/overload` and `re/pat_advanced`.
- [x] Full run of `CC-COMPILED` with `e407189d`: 536 of 540 with the
      harness, `known_errors.txt` has 24 COMPAT and 2 known errors,
      `re/overload` and `re/pat_advanced`. `lib/overload` (the in-memory
      handle of a BEGIN block) and `op/gv` 280, 282 (a proxy constant of
      a package which CC includes late was upgraded to a glob) are fixed
      since and pass with the harness.
- [x] `BC-COMPILED` with 5.44: 512 of 540 pass, `known_errors.txt` has 26
      COMPAT and 2 known errors, `re/overload` and `re/pat_advanced`.
      Fixed from its first run: `lib/less` (the method cache of a glob),
      `lib/builtin` and `op/lexsub` (the call checker of an imported
      builtin function), `op/hash-rt85026` (custom ops, `op_custom`),
      `re/pat` (`${^LAST_SUCCESSFUL_PATTERN}`), and the ones of cperl
      above.

## agentzh port

- [ ] Continue the port topic by topic, Bytecode first, then C.
- [x] `t/agentzh/` is merged into `t/`: its 287 blocks are `t/TESTS`
      109-395, with his block number in the separator line, which the
      numbers below are. `t/bytecode.t` runs them, `t/c.t` and
      `t/c_o3.t` with `.git` or `BC_CORPUS=1`, 25 minutes each. The other
      drivers of `t/TESTS` run 1-50 (and 101-108 with CC) as before. The
      TODO lists are in `t/bytecode.t` and `todo_tests_default`.
      At `9c4e46b1`, of 287: C -O0 fails 156 with perl 5.44 and 135 with
      cperl, -O3 159 and 138, Bytecode 83 and 78. cperl skips 39 blocks
      which need a newer perl.
      At `570ff169` (tied arrays, OOK strings and XSLoader args of
      BEGIN): C -O0 fails 151 with perl 5.44 and 130 with cperl, -O3 154
      and 132; 131, 132, 247, 358, 368 and 167 (cperl -O3) are off the
      TODO lists. 205 since the fix for the weak reference to an lvalue.
      After the fixes found by the first CC run of the blocks (static
      strings, DESTROY at the exit, tied DATA, constant references): C -O0
      fails 146 with perl 5.44 and 125 with cperl, -O3 143 and 123; 130,
      197, 255, 256 and 216 (5.44 -O3) are off the TODO lists.
- [x] Compile-time memory of CC: cc1 needed 2.1 GB and the assembler
      1 GB for `use Math::BigInt` with CC -O2 (block 132, 21 MB of C).
      It is the volume: a million macro expansions with their places,
      garbage collected only when the heap doubled, 36 MB of debug info
      for `as`, 85000 lines of `perl_init` with the last 37000 in one
      function, and the points-to analysis for a main program of 28000
      lines. Fixed with gcc flags from `Makefile.PL` (`extra_cflags` of
      `B::C::Config`), `-fppaddr` for CC and the split of `perl_init`:
      see Changes. Block 132 and 20 CC core tests, with the biggest ones
      (re/pat, lib/overload, op/coreamp), compile one at a time in a unit
      with `MemoryMax=2G`.
      `dev/memct.sh <core test>` and `dev/memcc.sh <name>` sample the RSS
      of cc1 and as, results in `/var/tmp/bcc/mem/`.
- [ ] What is left of it: the functions and the static data of the whole
      program are in memory at once, 800 MB to 1 GB of cc1 for 15 to
      20 MB of C. Only several C files would change that (extern data,
      one file per package). clang is not measured.
- [x] Block 205 (a weak reference to a substr lvalue of BEGIN) let
      B::C itself grow without end, 6.7 GB in 24 seconds until "Out of
      memory": unnoticed since the block was TODO. The lvalue was saved
      again via its backref magic. Passes with C -O0, -O3 and CC on
      both perls. A block is the text before its separator line in
      `t/TESTS`: `dev/blocks.pl N` prints it.
- [x] The blocks with C -O1, -O2, -O4 (`BC_CORPUS=1 t/c_o1.t` ...): the
      same ones fail with -O1 and -O2 as with -O0, they share its TODO
      list. -O4 has 31 more with perl 5.44 and 32 with cperl, mostly
      crashes with its static padlists, as with a string eval: "very
      unsafe, rarely works". `c_o1` with cperl was not run.
- [x] The blocks with CC (`BC_CORPUS=1 t/cc.t`, 3.5 hours): the first run
      (`dev/corpall.sh`) had 160 failures of 395 with perl 5.44 and 130
      with cperl. With the fixes for the 14 which failed with CC only,
      the failed ones again (`dev/corp2.sh`): 143 and 120. The TODO list
      of CC is the one of C without 242, 322, 325, 327, 337-339, which
      pass with CC, and with 216 for perl 5. `cc_o1` with 5.44 fails the
      same. The gcc of a block has 20 minutes with CC, 371 (bigint)
      needed more than 5 at a load of 16.
- [x] `cc_o1` with cperl fails the list too. `cc_o3` had 206, 331, 372
      and with cperl 184 more: with `-fno-magic` of `-O3` an assignment
      to `$SIG{...}` installed no handler. Fixed, they pass with CC -O3,
      and block 108 (a tied lexical) of `t/cc_o3.t` is off its TODO list.
- [x] Rerun `t/agentzh/c.t` with both perls and update `t/agentzh/TODO`.
      At `2dee3188`: perl 5.44 125 pass, 161 TODO blocks fail; cperl 146
      pass, 138 fail; 39 of the TODO blocks pass now with each. 252
      crashed, a tied element reference of type T, 275 and 280 failed an
      assertion of cperl, a qr object without mother_re: fixed, with 244.
- [ ] Bytecode: 67 TODO blocks fail with 5.44, 59 with
      cperl (83 and 78 at `b12ea035`, before 144 and 133).
      Fixed since: the state of the process which a BEGIN block left,
      `%ENV`, umask and the selected handle (245, 292, 329, 369), tied
      handles (351, 355, 360), the placeholders of a restricted hash
      (367), uvar magic (190), an XSUB as stash entry (251), the sub of
      a stash entry for a glob of a BEGIN block (381), a qr object with
      a code block (161, 189), charnames of a `qr''` (395).
      Left: the attributes, whose BEGIN block is run again (289, 330);
      the std handles opened in a BEGIN block, perl has no file name
      of a handle (373, 378-380, 383, 387-390, 393, 394); UNITCHECK
      (370); the buckets of `keys(%h) = 512` (363) and the iterator of
      `%ENV` (385) need instructions; the data below a tie (357, 358).
      Fixed: glob copies as stash entries (322, 328-336,
      347), tied element references (244, 246, 250, 252), the utf8 cache
      (258, 259), `use vars` (264), `:method` of an XSUB (204), aliases of
      core subs (208, 218), booleans (89), the alias of a lexical sub
      (141). The rest are single cases: `BEGIN { delete $main::{"Foo::"}
      }` with subs and globs of the deleted stash, XSUBs installed by
      hand, `$~` and `$=` of STDOUT (366), weak references to XSUBs
      (281). 364 is the `-qq` of the test, see O.pm below.
- [ ] To clear with Yichun: the cperl breakage in his fork, the license
      lines, the ByteLoader format version, the git history.

## ByteLoader

- [x] ByteLoader 0.14: the format version is bumped for the new
      instructions since 1.58_03.
- [ ] An instruction is a byte: perl 5.44 has 0 to 254, one is left,
      cperl 0 to 246.
      The next ones need an escape instruction with a second byte, in
      `bytecode.pl`, Assembler and Disassembler. The new ones,
      `pregcomp_src`, `pregcomp_arg`, `pregcomp_expr`, and the
      placeholder as special SV after the ones of B are in 0.14 too:
      an older 0.14 loader does not know them.

## B::CC

- [x] `-O1`, `-ffreetmps-each-bblock`: delayed FREETMPS to the end of the
      basic block, so an object held by a temp was destroyed late there.
      Now as `-ffreetmps-each-loop` of `-O2`, only omitted after a
      statement of inlined ops.
- [x] The global `dJMPENV;` of `C.pm` is gone: the two END block runners
      of B::C have their own.
- [x] `%need_curcop` is removed: `doop` always writes `PL_curcop`.
- [ ] `O.pm`: with `-q` and `-qq` it closes STDOUT and reopens it for the
      backend. The layers of `use open ':std'` are lost, and
      `IoLINES_LEFT` is the page length: the compiled program writes no
      top-of-form format. perlcc and the core tests compile without.
- [x] try/catch is compiled, as `entertry` with its own JMPENV: a die
      caught by a `catch` continued the rest of the function in the run
      loop, with the static ops. 2e6 calls of a sub with a try block
      which dies every second time: 1.05s, before 1.10s (perl 1.32s),
      the die itself is the cost. `finally` and `defer` blocks still run
      with their ops, from the savestack.
- [x] The first run of the blocks 109-395 with `t/cc.t` found 14 blocks
      which fail with CC only, all fixed: the class feature (114,
      120-124, 194, 198), a static buffer for a writable string (241,
      243), `goto &xsub` in a `__WARN__` handler (206), a method cache
      entry saved as sub (318), a `use bigint` constant as index (371),
      and with cperl the entersub which cperl changed to enterxssub (250).
- [ ] 216 with CC: `our $r = Ref->new; our $h = Holder->new($r)`, and the
      DESTROY of `$h` calls a method of `$r`. Without static scalars the
      order of the destruction at the exit is the order of the arenas,
      as with perl, where it happens to fit.
- [x] `t/issue201.t` with cperl: "Subroutine &version masks new package
      version". perlcc had a sub `version`, cperl warns when `version.pm`
      is loaded then. Renamed.
- [x] One PP_EVAL: the macro of `cc_runtime.h` for 5.10 and later was
      overridden by the one which `output_runtime` printed.
- [x] `PL_curcop` in a basic block within a statement, as a branch of
      `?:`, was the one of a statement before, or of the block which was
      compiled before: `confess` and `Carp::longmess` had no args, `**
      Incomplete caller override detected **` (`lib/inline` 73 with
      cperl). Written before each jump and at the end of a block.
- [x] cperl: the init of a `:const` variable or field (`lib/fields`), the
      assignment to a folded `:const` lexical (`5 = 6;` in the C code).
- [x] nbody with `-O2` was as slow as perl, 3.9s instead of 0.05s, since
      `2602c67d` and `d435b9bc`: no array was a C array, no sub a C
      function. The REFCNT without the BEGIN references of
      `count_begin_refs` did not match the holders of an array, a sub
      held by a reference in its stash was counted twice, and with the
      sound arithmetic two values which may be integers are an SV: the
      elements of an array with a 0 among doubles, and `sqrt`. Fixed,
      `t/cc_bench.t` checks the `-Dy` comments of the seven arrays and
      three subs.
- [x] spectral-norm with `-O2`, 2.5s instead of 0.27s: `1 / $div` of two
      integers was an SV, so `eval_A` no C function. An integer constant
      as dividend gives a double, as `pp_divide`. Now 0.5s with the
      non-LTO perl.
- [x] fib, and every other sub with `+`, `-`, `*` of integers, was no C
      function since the sound arithmetic: an overflow gives a double.
      fib(32) 1.06s instead of 0.005s, sieve as sub 0.33s instead of 0.11s
      (README). Decided with the user: speculative integers. In a variant
      for a direct sub they are `IV` with an overflow check
      (`__builtin_add_overflow`), as `**`, `++`, `--` and `-` of integers.
      With an overflow `bc_deopt` is set and all direct subs return, up to
      the call in a function which is not a direct sub: it calls the sub
      compiled as every other sub, with the arguments which are still on
      the perl stack (`direct_guarded` in `pp_entersub`, the op after the
      call is a basic block leader). So such a sub is pure: no store into
      a native array of another function, else it is not direct. After 4
      overflows its C function is off. The calls with unknown argument
      types are guarded the same way: `BC_PLAIN_IV`, `BC_PLAIN_NV` of the
      arguments on the stack. fib(32) 0.018s, sieve as sub 0.10s.
- [x] The integers of a function which is not a direct sub, as the main
      program, were not speculated: sieve 0.30s, README 0.19s, `$k = $i
      + $i` and `$k += $i` were checked SVs. Now with `-fspeculate` of
      `-O2`: `+ - * % ++ --` of two integers are C integers with an
      overflow check, and a lexical with only such values is in a C
      variable (`{xint} => int, checked`). No second copy of the
      function: each such op has both branches, and `bc_gen` of the
      call says which one runs. With the first overflow the pending C
      integers are stored into their SVs, which hold the values from
      then on, and the ops are the checked ones as before
      (`spec_binop`, `B::Stackobj::VALID_SPEC`). A speculated lexical
      which is loaded from its SV is checked to be an IV, so the C
      integers do not depend on the other ops. The type `xint` is the
      `any` of a type set with a soft flag, every rule but the ones
      for it sees `any`.
- [ ] `bc_gen` is set for the rest of the call, in the main program for
      the rest of the run: after one overflow all its integers are
      checked SVs again. An integer of an unknown scalar is not
      speculated: `$sum += $h{$k}`, `my $n = shift; $n - 1`. Unary `-`,
      `abs` and `**` of a speculated integer are the perl ops. Nothing
      in a function with `goto`, and in an eval block the lexicals are
      in their SVs.
- [ ] The sieve of the main program is still 2x slower than as sub:
      the contexts of its loops, `my $k` and the statements are the ones
      of perl. And `-O1` has no inference: nbody with `-O1` is as slow
      as perl now (README 1.07s and 1.55s), every operand is checked,
      `bc_num`.
- [ ] The element types of a native array are shared by the sub and its
      variants: `push @a, $i * 2` in a sub is `any` for the sub itself,
      so `@a` is no C array in its direct variant either.
- [x] cperl: `my ($x, $y) = @_;` is a `signature` op (`/FAKE`), its
      lexicals were no parameters for `ipo_scan`: no direct sub, and
      no inferred types in any function with a signature op, an
      unknown op with aux. And cperl inlines small subs itself
      (`cvcheck`), whose pad entry holds the sub: not closed. Now
      `sig_lexicals` decodes its actions: the lexicals of a fake one
      and of a signature with mandatory scalars only are the
      parameters, `pp_cvcheck` takes the branch with the call if that
      is direct.
- [ ] cperl: a signature with a type, a default or a slurpy parameter
      is no direct sub. The body of a sub which cperl inlined and which
      is no direct sub runs its `aassign` as perl op.
- [x] A die of inlined code in an eval block lost the stores into typed
      lexicals of the block, as `eval { $i++; $x = 7 % $zero }`: found
      with the tests of the speculated integers, as the double
      constants which were inlined with 15 digits.
- [ ] Native arrays: an element in a list is its value, not an alias:
      `print $a[0], f()` prints the old value, if `f` stores into
      `$a[0]`. `++` and `--` of an element of an `IV` array wrap.
- [ ] spectral-norm is still 1.8x slower than before the sound arithmetic:
      `$sum += eval_A($i, $_) * $_[$_]` checks `$_[$_]` and `$sum` at
      run-time (`bc_num`, `bc_multiply`, `bc_add`), they may be strings
      or objects. `@_` holds only the doubles of `map`, but the type of
      the elements of `@_` is not inferred through the lists.
- [ ] The typing depends on the order of the inference: an array which
      had only integers at its first load keeps `int` in the types of
      that load, also when a double is stored later, and its sum is an
      SV then (`$a[1] = $a[1] * $a[2]` with `@a = (0, 1.5, ...)` filled
      at run-time). Sound, but slower than needed.

## Before the release

- [x] `t/programs.t` and `t/bytecode.t` with both perls at `a5830212`:
      programs 124 pass and 6 TODO with 5.44, 186 and 9 with cperl;
      bytecode 310 and 317 of 395 pass, the rest is TODO.
- [x] All 143 `t/*.t` with both perls at `3afb9563`
      (`dev/txrel2.sh`, `/var/tmp/bcc/txrel-544.sum` and
      `txrel-c532.sum`), with the 395 blocks for `t/c.t` and
      `t/c_o3.t`, in a unit with `MemoryMax=3G` at a load of 15: perl
      5.44 3809 pass, cperl 3833. `t/modules.t` and `t/issue206.t` pass
      with both. Failed: `t/manifest.t` in a build dir with an empty
      `.git` (passes in the repo), with cperl `t/issue201.t` (the
      warning of its `version.pm`) and block 167 of `t/c_o3.t`, a gcc
      timeout after 300s, now 1200s.
- [x] Once more at `4c3ac89a`: all 143 `t/*.t`, perl 5.44 3813 pass,
      cperl 3845 (`/var/tmp/bcc/txrel-544.sum`, `txrel-c532.sum`). Only
      `t/manifest.t` fails, in the build dir. `t/c_o4.t` has 9 TODO
      failures of 50 with both, before 8: the ones of the corpus run of
      12-31, -O4 is flaky. The two TODO tests of `t/perldoc.t` pass with
      5.44, with cperl `t/issue201.t`, block 167 of `t/c_o3.t`, and 8
      more TODO tests of `t/modules.t`. 20 core tests with CC `-O2`
      through the harness pass with both perls, and the blocks 109-395
      with `t/cc_o3.t`: perl 5.44 253 pass, 142 TODO, cperl 275 and 120.
- [x] Benchmarks with the LTO perls, gated at a 1 minute load below 3
      (`GATE=3 GATEMAX=8640 dev/bench2.sh`, `/var/tmp/bcc/bench7.out`).
      The sound arithmetic costs: `-O1` and `-O2,-fno-type-infer` are as
      slow as perl with nbody (3.63 and 3.17, before 1.07 and 1.55),
      spectral-norm with `-O2` 0.46 and 0.48 (0.26), fib(32) 0.012 and
      0.018 (0.005), the sieve of the main program 0.30 and 0.35 (0.19).
      All rows are of `4c3ac89a`.
- [x] README: the benchmarks, without the column of the version before
      the native arrays.
- [x] At `d909daf2`, with the speculated integers and the cperl
      signatures: the 41 dist tests with CC (`t/cc*.t`, the issue
      tests with CC and more, `/var/tmp/bcc/sp2.out`) pass with both
      perls, `t/cc_infer.t` with 30 tests. 20 core tests with CC `-O2`
      through the harness pass with both, and the blocks 109-395 with
      `t/cc_o3.t` are as before: perl 5.44 253 pass, 142 TODO, cperl
      275 and 120. Only B::CC, B::Stackobj and `cc_runtime.h` changed,
      the tests of C and Bytecode were not run again.
- [x] Benchmarks at `d909daf2` with the LTO perls, gated at a load
      below 3 (`/var/tmp/bcc/bench8.out`, the spectral-norm row of 5.44
      once more in `bench9.out`: its first 0.525 was noise, the C code
      is the same with `-fno-speculate`). The sieve of the main program
      0.21 and 0.23 (0.30 and 0.35), 5.5x faster than perl, as sub
      0.10. fib(32) 0.011 and 0.018, nbody 0.046 and 0.050,
      spectral-norm 0.46 with both. 3000000 calls of `add` and `dist`
      with `my ($x, $y) = @_;` 0.23 with cperl (perl 1.38), 0.25 with
      5.44 (`/var/tmp/bcc/sp/sig.pl`).
- [x] Full runs with cperl at `679b387e`, before the merge into master:
      all 546 core tests with CC `-O2` (`/var/tmp/bcc/coreCCg/sum.txt`)
      and with C `-O3` (`coreCg`), 544 clean each, `re/overload` 86 and
      `re/pat_advanced` 800, 801 are the TODO of both. Bytecode 518 of
      536 as before (`bczc/sum.txt`). All 143 `t/*.t`: 3854 pass,
      `t/manifest.t` fails in the build dir only
      (`txrel-c532.sum`). The Bytecode commits up to `b392be74` with
      the 15 dist tests which use Bytecode or the ByteLoader and both
      perls: no failure (`bcv-c532.sum`, `bcv-544.sum`).
- [x] Full runs with perl 5.44 at `4a15b6a7`, after the merge: the 552
      core tests, with the 12 of `t/class`, with CC `-O2`
      (`/var/tmp/bcc/g544CC/sum.txt`) and with C `-O3` (`g544C`), 550
      clean each, `re/overload` 86 and `re/pat_advanced` 800, 801 are
      the TODO of both. Bytecode 527 of 542 (`g544BC`), the 15 are
      COMPAT. All 143 `t/*.t`: 3857 pass, `t/manifest.t` fails in the
      build dir only (`txrel-544.sum`). Nothing to fix.
- [ ] Blog post, with the credit to Stalin for the flow analysis. A
      draft is in `/var/tmp/bcc/blog-1.58_04.md`, not in the repo.
