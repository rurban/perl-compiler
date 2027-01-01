/*    cc_runtime.h
 *
 *    Copyright (C) 1999, 2000, 2001, 2004, 2006, 2008 by Larry Wall and others
 *
 *    You may distribute under the terms of either the GNU General Public
 *    License or the Artistic License, as specified in the README file.
 *
 */

#ifndef G_ARRAY /* removed for the core with 5.35.1 */
# define G_ARRAY G_LIST
#endif
#define DOOP(ppname) PUTBACK; PL_op = ppname(aTHX); SPAGAIN
#define CCPP(s)   OP * s(pTHX)

/* The left arg of += and -=: undef is 0 without a warning, as with USE_LEFT
   in pp_add, pp_subtract, pp_i_add and pp_i_subtract. */
#ifndef SvNV_nomg
# define SvNV_nomg(sv) SvNV(sv)
#endif
#ifndef SvIV_nomg
# define SvIV_nomg(sv) SvIV(sv)
#endif
#ifndef PERL_STATIC_INLINE
# define PERL_STATIC_INLINE static
#endif
PERL_STATIC_INLINE NV
bc_nv_use_left(pTHX_ SV *sv)
{
    SvGETMAGIC(sv);
    return SvOK(sv) ? SvNV_nomg(sv) : 0.0;
}
PERL_STATIC_INLINE IV
bc_iv_use_left(pTHX_ SV *sv)
{
    SvGETMAGIC(sv);
    return SvOK(sv) ? SvIV_nomg(sv) : 0;
}

/* Arithmetic on values which are not known to be numbers at compile-time.
   An IV within the precision of an NV is exact as both. */
#ifdef NV_PRESERVES_UV
# define BC_NV_INT(n) ((n) > (NV)IV_MIN && (n) < (NV)IV_MAX)
#else
# define BC_NV_INT(n) ((n) > -(NV)((UV)1 << NV_PRESERVES_UV_BITS) \
                       && (n) < (NV)((UV)1 << NV_PRESERVES_UV_BITS))
#endif

/* The number of a plain scalar: 1 with *iv, also for an integral NV as
   SvIV_please does it, 0 with *nv. -1 for the perl op: a string, undef, a UV,
   a reference, which may be overloaded, or a value with get magic. */
PERL_STATIC_INLINE int
bc_num(SV *sv, IV *iv, NV *nv)
{
    const U32 f = SvFLAGS(sv);
    if (f & (SVf_ROK|SVs_GMG|SVf_IVisUV))
        return -1;
    if (f & SVf_IOK) {
        *iv = SvIVX(sv);
        return 1;
    }
    if (f & SVf_NOK) {
        const NV n = SvNVX(sv);
        if (BC_NV_INT(n)) {
            const IV i = (IV)n;
            if ((NV)i == n) {
                *iv = i;
                return 1;
            }
        }
        *nv = n;
        return 0;
    }
    return -1;
}

/* An argument of a guarded call of a direct sub, see direct_guarded in
   B::CC: only an IV, or only an NV. Not a string or a bool with a number,
   a UV, a reference, or a value with get magic. */
#define BC_PLAIN_IV(sv) \
    ((SvFLAGS(sv) & (SVf_IOK|SVf_NOK|SVf_POK|SVf_ROK|SVs_GMG|SVf_IVisUV)) == SVf_IOK)
#define BC_PLAIN_NV(sv) \
    ((SvFLAGS(sv) & (SVf_IOK|SVf_NOK|SVf_POK|SVf_ROK|SVs_GMG)) == SVf_NOK)
/* The value of a speculated integer lexical, see spec_binop in B::CC: the
   perl ops compute with its IV. Also with the string or the NV of it. */
#define BC_SPEC_IV(sv) \
    ((SvFLAGS(sv) & (SVf_IOK|SVf_ROK|SVs_GMG|SVf_IVisUV)) == SVf_IOK)
/* Loads it from its SV, after a perl op may have stored into it. With
   anything else than an IV the function leaves its C integers: deopt
   stores them into their SVs and sets bc_gen. Not yet assigned it is 0. */
#define BC_SPEC_LOAD(sv, iv, deopt) \
    STMT_START {					\
	if (!bc_gen) {					\
	    if (LIKELY(BC_SPEC_IV(sv))) iv = SvIVX(sv);	\
	    else if (SvOK(sv)) { deopt }		\
	    else iv = 0;				\
	}						\
    } STMT_END

#if (defined(__GNUC__) && __GNUC__ >= 5) || defined(__clang__)
# define BC_ADD_OVF(a, b, res) __builtin_add_overflow(a, b, res)
# define BC_SUB_OVF(a, b, res) __builtin_sub_overflow(a, b, res)
# define BC_MUL_OVF(a, b, res) __builtin_mul_overflow(a, b, res)
#else
# define BC_ADD_OVF(a, b, res) \
    ((((b) > 0 && (a) > IV_MAX - (b)) || ((b) < 0 && (a) < IV_MIN - (b))) \
     ? 1 : (*(res) = (a) + (b), 0))
# define BC_SUB_OVF(a, b, res) \
    ((((b) < 0 && (a) > IV_MAX + (b)) || ((b) > 0 && (a) < IV_MIN + (b))) \
     ? 1 : (*(res) = (a) - (b), 0))
/* only of two 32 bit values, else the perl op */
# define BC_MUL_OVF(a, b, res) \
    (((a) != (IV)(I32)(a) || (b) != (IV)(I32)(b)) \
     ? 1 : (*(res) = (a) * (b), 0))
#endif

/* The operands as of bc_num, or of a C value: lt and rt are 1 for the IV, 0
   for the NV. As the perl ops two integers give an integer. False with an
   overflow, for the perl op: it has the UV or NV. */
#define BC_ARITH(name, OVF, op)						\
PERL_STATIC_INLINE bool							\
name(pTHX_ SV *targ, int lt, IV li, NV ln, int rt, IV ri, NV rn)	\
{									\
    if (lt && rt) {							\
        IV res;								\
        if (OVF(li, ri, &res))						\
            return FALSE;						\
        sv_setiv(targ, res);						\
    }									\
    else								\
        sv_setnv(targ, (lt ? (NV)li : ln) op (rt ? (NV)ri : rn));	\
    return TRUE;							\
}
BC_ARITH(bc_add,      BC_ADD_OVF, +)
BC_ARITH(bc_subtract, BC_SUB_OVF, -)
BC_ARITH(bc_multiply, BC_MUL_OVF, *)

/* As pp_divide: an NV, also of two integers. The exact integer of an
   integer above 2**53, and the die for a zero, are of the perl op. */
PERL_STATIC_INLINE bool
bc_divide(pTHX_ SV *targ, int lt, IV li, NV ln, int rt, IV ri, NV rn)
{
    const NV l = lt ? (NV)li : ln;
    const NV r = rt ? (NV)ri : rn;
    if (r == 0.0 || (lt && rt && !BC_NV_INT(l)))
        return FALSE;
    sv_setnv(targ, l / r);
    return TRUE;
}

/* As pp_modulo of two integers, or of NVs within the IV range, which are
   truncated: the result has the sign of the right operand. A zero, which
   dies, and anything larger or no number are of the perl op. */
PERL_STATIC_INLINE bool
bc_modulo(pTHX_ SV *targ, int lt, IV li, NV ln, int rt, IV ri, NV rn)
{
    UV l, r, ans;
    if (!lt) {
        if (!(ln > (NV)IV_MIN && ln < (NV)IV_MAX))
            return FALSE;
        li = (IV)ln;
    }
    if (!rt) {
        if (!(rn > (NV)IV_MIN && rn < (NV)IV_MAX))
            return FALSE;
        ri = (IV)rn;
    }
    if (!ri)
        return FALSE;
    l = li < 0 ? (UV)0 - (UV)li : (UV)li;
    r = ri < 0 ? (UV)0 - (UV)ri : (UV)ri;
    ans = l % r;
    if (((li < 0) != (ri < 0)) && ans)
        ans = r - ans;
    sv_setiv(targ, ri < 0 ? -(IV)ans : (IV)ans);
    return TRUE;
}

/* The same of two IVs, for the speculated integers: BC_MOD_ZERO is true for
   the perl op, as the overflow checks. */
PERL_STATIC_INLINE IV
bc_imod(IV li, IV ri)
{
    const UV l = li < 0 ? (UV)0 - (UV)li : (UV)li;
    const UV r = ri < 0 ? (UV)0 - (UV)ri : (UV)ri;
    UV ans = l % r;
    if (((li < 0) != (ri < 0)) && ans)
        ans = r - ans;
    return ri < 0 ? -(IV)ans : (IV)ans;
}
#define BC_MOD_ZERO(a, b, res) ((b) == 0 ? 1 : (*(res) = bc_imod(a, b), 0))

/* An end of the range of a C loop which is not known to be a number, with
   a number as the other end: its integer, as pp_enteriter takes it for a
   range of numbers, with S_outside_integer of pp_ctl.c. */
PERL_STATIC_INLINE IV
cc_range_end(pTHX_ SV *sv)
{
    SvGETMAGIC(sv);
    if (SvOK(sv)) {
        const NV nv = SvNV_nomg(sv);
        bool outside = cBOOL(Perl_isinfnan(nv));
#ifdef NV_PRESERVES_UV
        if (nv < (NV)IV_MIN || nv > (NV)IV_MAX)
            outside = TRUE;
#else
        if (nv <= (NV)IV_MIN)
            outside = TRUE;
        else if (nv > 0 && (nv > (NV)UV_MAX || SvUV_nomg(sv) > (UV)IV_MAX))
            outside = TRUE;
#endif
        if (outside)
            Perl_croak(aTHX_ "Range iterator outside integer range");
    }
    return SvIV_nomg(sv);
}

/* -1, 0, 1 as <=>, or 2 with a NaN */
PERL_STATIC_INLINE int
bc_ncmp(int lt, IV li, NV ln, int rt, IV ri, NV rn)
{
    if (lt && rt)
        return li < ri ? -1 : li > ri;
    else {
        const NV l = lt ? (NV)li : ln;
        const NV r = rt ? (NV)ri : rn;
        return l < r ? -1 : l > r ? 1 : l == r ? 0 : 2;
    }
}

#define PP_LIST(g) do {			\
	dMARK;				\
	if (g != G_ARRAY) {		\
	    if (++MARK <= SP)		\
		*MARK = *SP;		\
	    else			\
		*MARK = &PL_sv_undef;	\
	    SP = MARK;			\
	}				\
   } while (0)

/* As pp_sassign: the taint of the statement does not go to the target with
   an untainted source. The macro read a variable left of the function, not
   its argument: SEGV with -T when that was not set (op/taint.t). */
#define MAYBE_TAINT_SASSIGN_SRC(sv) \
    if (PL_tainting && PL_tainted && !SvTAINTED(sv)) \
        TAINT_NOT

/* As pp_preinc: only a plain IV is incremented inline. Not a tied or
   otherwise magical value (the cached IOK skipped its FETCH), not
   IV_MAX, a UV, a reference or a readonly value. */
#define PP_PREINC(sv) do {	\
	if ((SvFLAGS(sv) & (SVf_THINKFIRST|SVs_GMG|SVf_IVisUV|SVf_IOK|SVf_NOK \
                            |SVf_POK|SVp_NOK|SVp_POK|SVf_ROK)) == SVf_IOK \
            && SvIVX(sv) != IV_MAX)	\
            ++SvIVX(sv);	\
	else			\
	    sv_inc(sv);		\
	SvSETMAGIC(sv);		\
    } while (0)

/* Since the 5.23.8 context stack rework a loop has no scope of its own,
   the savestack floor is in the context. */
#if PERL_VERSION >= 24
#define PP_UNSTACK do {		\
	TAINT_NOT;		\
	PL_stack_sp = PL_stack_base + cxstack[cxstack_ix].blk_oldsp;	\
	FREETMPS;		\
	LEAVE_SCOPE(cxstack[cxstack_ix].blk_oldsaveix); \
	SPAGAIN;		\
    } while(0)
#else
#define PP_UNSTACK do {		\
	TAINT_NOT;		\
	PL_stack_sp = PL_stack_base + cxstack[cxstack_ix].blk_oldsp;	\
	FREETMPS;		\
	oldsave = PL_scopestack[PL_scopestack_ix - 1]; \
	LEAVE_SCOPE(oldsave);	\
	SPAGAIN;		\
    } while(0)
#endif

/* Anyone using eval "" deserves this mess. Used by entereval and dofile.

   The retop of the new eval context is nulled, to run the eval here. A
   failed eval or do FILE has none: then the top context is the one of
   the caller, as of a loop, whose my_op is at the place of retop:
   cx_poploop crashed with a for my loop since 5.38, next and redo before.
   Up to 5.8 pp_entereval did set the retstack to next.

   A die which is caught by an eval {} or try within the code of the eval
   lands here, as it was entered with this env: its code is continued
   here as in docatch. Passed on to the env of perl_run it was continued
   in the main run-loop, which ended at the leaveeval without retop: the
   program exited silently (lib/dumpvar.t, lib/utf8.t, op/coreamp.t).
   Not the die of the eval itself while it is compiled, as of a use: its
   retop is still the next op, which is continued in C. */
#if PERL_VERSION >= 14
# define BC_EVAL_RESTART (PL_restartop && PL_restartjmpenv == PL_top_env)
# define BC_EVAL_RESTARTED PL_restartjmpenv = NULL
#else
# define BC_EVAL_RESTART 0
# define BC_EVAL_RESTARTED NOOP
#endif
#if PERL_VERSION > 9
# define BC_EVAL_NO_RETOP(cxix)			\
	if (cxstack_ix > cxix)			\
	    cxstack[cxstack_ix].blk_eval.retop = Nullop
#else
# define BC_EVAL_NO_RETOP(cxix)	PL_retstack[PL_retstack_ix - 1] = Nullop
#endif
/* A function of its own: the setjmp is not in the function of the eval.
   With one in a function every call of it gets an abnormal edge to it. gcc
   -O2 did not finish a main program with 500 evals within an hour
   (op/signatures.t). */
static void
bc_pp_eval(pTHX_ OP *(*ppaddr)(pTHX), OP *nxt) PERL_UNUSED_DECL;
static void
bc_pp_eval(pTHX_ OP *(*ppaddr)(pTHX), OP *nxt)
{
    dJMPENV;
    int ret;
    const I32 cxix_eval = cxstack_ix;
    JMPENV_PUSH(ret);
    switch (ret) {
    case 0:
	PL_op = ppaddr(aTHX);
	BC_EVAL_NO_RETOP(cxix_eval);
	if (PL_op != nxt) CALLRUNOPS(aTHX);
	JMPENV_POP;
	break;
    case 1: JMPENV_POP; JMPENV_JUMP(1);
    case 2: JMPENV_POP; JMPENV_JUMP(2);
    case 3:
	if (BC_EVAL_RESTART && PL_restartop != nxt) {
	    BC_EVAL_RESTARTED;
	    PL_op = PL_restartop;
	    PL_restartop = 0;
	    CALLRUNOPS(aTHX);
	    JMPENV_POP;
	    break;
	}
	JMPENV_POP;
	if (PL_restartop && PL_restartop != nxt)
	    JMPENV_JUMP(3);
    }
    /* A goto or a last out of the eval and of its sub unwound their
       contexts, and the run-loop above ran the rest of the program to its
       end: sub bar { eval "goto $label" }. Nothing is next, the op after
       the eval asserted or popped a context of another sub at its
       leavesub (op/goto.t). */
    PL_op = cxstack_ix < cxix_eval ? NULL : nxt;
}
#define PP_EVAL(ppaddr, nxt) do {		\
	PUTBACK;				\
	bc_pp_eval(aTHX_ ppaddr, nxt);		\
	if (!PL_op) return NULL;		\
	SPAGAIN;				\
    } while (0)

#if PERL_VERSION > 9

#define PP_ENTERTRY(label)  		\
	STMT_START {                    \
	    int ret;			\
	    JMPENV_PUSH(ret);		\
	    switch (ret) {		\
		case 1: JMPENV_POP; JMPENV_JUMP(1);\
		case 2: JMPENV_POP; JMPENV_JUMP(2);\
		case 3: JMPENV_POP; SPAGAIN; goto label;\
	    }                                      \
	} STMT_END

#else /* 5.6 and 5.8 */

#define PP_ENTERTRY(jmpbuf,label)  \
	STMT_START {                    \
		int ret;		\
		JMPENV_PUSH_ENV(jmpbuf,ret);			\
		switch (ret) {				\
			case 1: JMPENV_POP_ENV(jmpbuf); JMPENV_JUMP(1);\
			case 2: JMPENV_POP_ENV(jmpbuf); JMPENV_JUMP(2);\
			case 3: JMPENV_POP_ENV(jmpbuf); SPAGAIN; goto label;\
		}                                       \
	} STMT_END

#endif

#define PP_LEAVETRY \
	STMT_START { PL_top_env = PL_top_env->je_prev; } STMT_END
