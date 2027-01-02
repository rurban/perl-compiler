/* This loads bytecode in .plc files starting with PLBC.
   Produced by the B::Bytecode compiler.

   It might also be useful for JIT or ASM compiled
   PLJC .plc files where a full PE/COFF or MACHO/ELF format is not
   supported nor wanted, jumps are not patched,
   or a full executable dump is not possible.
*/

#include "EXTERN.h"
#include "perl.h"
#include "XSUB.h"
#include "byterun.h"

/* The compile-time side, for B::Bytecode: what the regex compiler did with
   a pattern is not to be seen in the compiled regexp.
   - A \N{name} left in a pattern, as with m'\N{name}', is resolved by the
     regex compiler with the charnames handler of %^H. A handler may have a
     state, and the module with it may not be there at load-time: its
     results are recorded here, for the regexp of the PMOP which is
     compiled.
   - The code blocks of a regexp, with the qr object they came from. */
#if PERL_VERSION >= 22
# define BL_CODE_BLOCKS
# ifndef PERL_EXT_RE_BUILD
#  define PERL_EXT_RE_BUILD	/* since 5.37.1 regcomp.h is for the core and ext/re */
# endif
# include "regcomp.h"
/* the list of the blocks got a struct of its own with 5.25.10 */
# if PERL_VERSION >= 26
#  define BL_RI_CB(ri)		(ri)->code_blocks->cb
#  define BL_RI_CB_COUNT(ri)	(ri)->code_blocks->count
# else
#  define BL_RI_CB(ri)		(ri)->code_blocks
#  define BL_RI_CB_COUNT(ri)	(ri)->num_code_blocks
# endif
#endif
/* the regex compiler resolves a \N{name} since 5.28, before only the lexer */
#if PERL_VERSION >= 28 && !defined(PERL_RC_STACK)
# define BL_COMPILE_HOOKS

static HV *bl_cn_calls = NULL;	/* the address of a regexp => AV of name, value, ... */
static AV *bl_cn_keep = NULL;	/* these regexps: their addresses are not used again */
static AV *bl_cn_cur = NULL;	/* the calls for bl_cn_pm */
static PMOP *bl_cn_pm = NULL;	/* the PMOP which is compiled */
static bool bl_cn_in = FALSE;
static bool bl_cn_on = FALSE;
static Perl_ppaddr_t bl_cn_entersub = NULL;
static Perl_check_t bl_cn_ck[3];
static Perl_ophook_t bl_cn_opfree = NULL;
static const int bl_cn_optypes[3] = { OP_MATCH, OP_QR, OP_SUBST };

/* the regexp of the PMOP is known: its calls are found by the regexp */
static void
bl_cn_done(pTHX)
{
    if (bl_cn_pm && bl_cn_cur) {
        REGEXP * const rx = PM_GETRE(bl_cn_pm);
        /* not the regexp which a run-time pattern got since */
        const bool runtime = (bl_cn_pm->op_flags & OPf_KIDS)
            && cUNOPx(bl_cn_pm)->op_first->op_type == OP_REGCOMP;
        if (rx && !runtime) {
            av_push(bl_cn_keep, SvREFCNT_inc_simple_NN((SV*)rx));
            (void)hv_store(bl_cn_calls, (char*)&rx, sizeof(rx), (SV*)bl_cn_cur, 0);
            bl_cn_cur = NULL;
        }
    }
    if (bl_cn_cur) {
        SvREFCNT_dec((SV*)bl_cn_cur);
        bl_cn_cur = NULL;
    }
    bl_cn_pm = NULL;
}

static OP *
bl_cn_ck_pmop(pTHX_ OP *o)
{
    int i;
    for (i = 0; i < 3; i++)
        if (o->op_type == bl_cn_optypes[i])
            break;
    o = i < 3 ? bl_cn_ck[i](aTHX_ o) : o;
    bl_cn_done(aTHX);
    if (bl_cn_on && (PL_opargs[o->op_type] & OA_CLASS_MASK) == OA_PMOP)
        bl_cn_pm = (PMOP*)o;
    return o;
}

static void
bl_cn_op_free(pTHX_ OP *o)
{
    if (bl_cn_opfree)
        bl_cn_opfree(aTHX_ o);
    if ((PMOP*)o == bl_cn_pm)
        bl_cn_done(aTHX);
}

/* new_constant() of toke.c calls the handler, the value of
   $^H{charnames}, with call_sv and the name as first argument. The call
   is done here, to see its result. */
static OP *
bl_cn_pp_entersub(pTHX)
{
    if (bl_cn_pm && !bl_cn_in && !PL_op->op_next
        && (PL_hints & HINT_LOCALIZE_HH) && !PM_GETRE(bl_cn_pm))
    {
        dSP;
        HV * const hh = GvHV(PL_hintgv);
        SV ** const svp = hh ? hv_fetchs(hh, "charnames", 0) : NULL;
        if (svp && *svp == TOPs && SP - (PL_stack_base + TOPMARK) == 2) {
            SV * const cv = POPs;
            SV * const name = newSVsv(TOPs);
            PMOP * const pm = bl_cn_pm;
            AV * const cur = bl_cn_cur ? bl_cn_cur : newAV();
            PUTBACK;
            ENTER;
            SAVEFREESV(name);
            SAVEBOOL(bl_cn_in);
            bl_cn_in = TRUE;
            /* the handler may load a file with patterns of its own */
            bl_cn_pm = NULL;
            bl_cn_cur = NULL;
            call_sv(cv, G_SCALAR);
            bl_cn_done(aTHX);
            bl_cn_pm = pm;
            bl_cn_cur = cur;
            av_push(cur, SvREFCNT_inc_simple_NN(name));
            av_push(cur, newSVsv(*PL_stack_sp));
            LEAVE;
            return NULL;	/* as an XSUB called by call_sv */
        }
    }
    return bl_cn_entersub(aTHX);
}

static void
bl_compile_hooks(pTHX_ int on)
{
    int i;
    if (on && !bl_cn_on) {
        bl_cn_on = TRUE;
        if (!bl_cn_calls) {
            bl_cn_calls = newHV();
            bl_cn_keep = newAV();
        }
        for (i = 0; i < 3; i++) {
            bl_cn_ck[i] = PL_check[bl_cn_optypes[i]];
            PL_check[bl_cn_optypes[i]] = bl_cn_ck_pmop;
        }
        bl_cn_opfree = PL_opfreehook;
        PL_opfreehook = bl_cn_op_free;
        bl_cn_entersub = PL_ppaddr[OP_ENTERSUB];
        PL_ppaddr[OP_ENTERSUB] = bl_cn_pp_entersub;
    }
    else if (!on && bl_cn_on) {
        bl_cn_on = FALSE;
        bl_cn_done(aTHX);
        /* the entersub ops made since keep the hook, which calls this */
        PL_ppaddr[OP_ENTERSUB] = bl_cn_entersub;
        PL_opfreehook = bl_cn_opfree;
        for (i = 0; i < 3; i++)
            PL_check[bl_cn_optypes[i]] = bl_cn_ck[i];
    }
}
#endif

#ifdef BL_CODE_BLOCKS
/* the regexp of a PMOP or REGEXP address of B */
static REGEXP *
bl_addr_rx(pTHX_ UV addr, int is_op)
{
    REGEXP *rx;
    if (!addr)
        return NULL;
    if (is_op) {
#ifdef BL_COMPILE_HOOKS
        if (INT2PTR(PMOP*, addr) == bl_cn_pm)
            bl_cn_done(aTHX);
#endif
        rx = PM_GETRE(INT2PTR(PMOP*, addr));
    }
    else
        rx = INT2PTR(REGEXP*, addr);
    return (rx && SvTYPE(rx) == SVt_REGEXP) ? rx : NULL;
}
#endif

/* Something arbitary for a buffer size */
#define BYTELOADER_BUFFER 8096

int
bl_getc(struct byteloader_fdata *data)
{
    dTHX;
    if (SvCUR(data->datasv) <= (STRLEN)data->next_out) {
      int result;
      /* Run out of buffered data, so attempt to read some more */
      *(SvPV_nolen(data->datasv)) = '\0';
      SvCUR_set(data->datasv, 0);
      data->next_out = 0;
      result = FILTER_READ(data->idx + 1, data->datasv, BYTELOADER_BUFFER);

      /* Filter returned error, or we got EOF and no data, then return EOF.
	 Not sure if filter is allowed to return EOF and add data simultaneously
	 Think not, but will bullet proof against it. */
      if (result < 0 || SvCUR(data->datasv) == 0)
	return EOF;
      /* Else there must be at least one byte present, which is good enough */
    }

    return *((U8 *) SvPV_nolen(data->datasv) + data->next_out++);
}

int
bl_read(struct byteloader_fdata *data, char *buf, size_t size, size_t n)
{
    dTHX;
    char *start;
    STRLEN len;
    size_t wanted = size * n;

    start = SvPV(data->datasv, len);
    if (len < (data->next_out + wanted)) {
      int result;

      /* Shuffle data to start of buffer */
      len -= data->next_out;
      if (len) {
	memmove(start, start + data->next_out, len + 1);
      } else {
	*start = '\0';	/* Avoid call to memmove. */
      }
      SvCUR_set(data->datasv, len);
      data->next_out = 0;

      /* Attempt to read more data. */
      do {
	result = FILTER_READ(data->idx + 1, data->datasv, BYTELOADER_BUFFER);
	
	start = SvPV(data->datasv, len);
      } while (result > 0 && len < wanted);
      /* Loop while not (EOF || error) and short reads */

      /* If not enough data read, truncate copy */
      if (wanted > len)
	wanted = len;
    }

    if (wanted > 0) {
      memcpy(buf, start + data->next_out, wanted);
      data->next_out += wanted;
      wanted /= size;
    }
    return (int) wanted;
}

static I32
byteloader_filter(pTHX_ int idx, SV *buf_sv, int maxlen)
{
    OP *saveroot = PL_main_root;
    OP *savestart = PL_main_start;
    struct byteloader_state bstate;
    struct byteloader_fdata data;
    int len;
    (void)buf_sv;
    (void)maxlen;

    data.next_out = 0;
    data.datasv = FILTER_DATA(idx);
    /* [perl #86186] Using tell(DATA) within __DATA__ file buffer is broken on Win32:
       Source filters were changed with 5.14 to read DATA in textmode, so \r\n are
       changed to \n on Windows only in our binary data.
     */
#if (PERL_VERSION < 17) && (PERL_VERSION > 7)
    PerlIO_binmode(aTHX_ PL_RSFP, IoTYPE_RDONLY, O_BINARY, 0);
#endif
    data.idx = idx;

    bstate.bs_fdata = &data;
    bstate.bs_obj_list = Null(void**);
    bstate.bs_obj_list_fill = -1;
    bstate.u.bs_sv = Nullsv;
    bstate.bs_iv_overflows = 0;

/* KLUDGE */
    /*  byterun loads incrementally from DATA, jitrun might require the whole
	buffer at once. best via mmap */
    if (byterun(aTHX_ &bstate)) {
	/* The rest of the file is the DATA handle, also when it is empty:
	   else the lexer closed it at EOF, and the DATA of an empty
	   __DATA__ section was a closed PerlIO. */
	len = SvCUR(data.datasv) - (STRLEN)data.next_out;
	if (len)
	    PerlIO_seek(PL_RSFP, -len, SEEK_CUR);
	PL_RSFP = NULL;
    }
    filter_del(byteloader_filter);

    if (PL_in_eval) {
        OP *o;

        PL_eval_start = PL_main_start;

        o = newSVOP(OP_CONST, 0, newSViv(1));
#if PERL_VERSION >= 37
        /* module_true: pp_leaveeval of a require needs a nextstate kid in
           the lineseq, for its cop_features. Not executed. */
        PL_eval_root = op_append_list(OP_LINESEQ, PL_main_root,
                                      newSTATEOP(0, NULL, o));
#else
        PL_eval_root = newLISTOP(OP_LINESEQ, 0, PL_main_root, o);
#endif
        PL_main_root->op_next = o;
        PL_eval_root = newUNOP(OP_LEAVEEVAL, 0, PL_eval_root);
        o->op_next = PL_eval_root;

        PL_main_root = saveroot;
        PL_main_start = savestart;
    }
#if PERL_VERSION > 21 && !defined(USE_CPERL)
    /* [perl #77452] v5.21.6-573-g34b5495156: the "use ByteLoader" sets
       parsed_sub, then block_end() appends a nulled nextstate to the empty
       main program, and newPROG() overwrites our PL_main_root and
       PL_main_start with this new LINESEQ, which only checks for a STUB.
       This broke ByteLoader with 5.22 [cperl #75]. cperl's newPROG()
       checks for the LINESEQ - STUB instead. */
    else if (PL_parser)
        PL_parser->parsed_sub = 0;
#endif
    /* Proof for [cperl #75] that newPROG() overwrites our main_start */
#if PERL_VERSION > 21 && defined(DEBUGGING)
    if (DEBUG_t_TEST_ && DEBUG_v_TEST_) {
      op_dump(PL_main_start);
      op_dump(PL_main_start->op_next);
    }
#endif
    return 0;
}

MODULE = ByteLoader		PACKAGE = ByteLoader

PROTOTYPES:	ENABLE

void
import(...)
  PREINIT:
    SV *sv = newSVpvn ("", 0);
  PPCODE:
    if (!sv)
      croak ("Could not allocate ByteLoader buffers");
    filter_add(byteloader_filter, sv);

void
unimport(...)
  PPCODE:
    filter_del(byteloader_filter);

#if defined(SvIsBOOL) && PERL_VERSION < 38

# A boolean, for the address of an SV of B: 1 if true, 2 if false, else 0.
# B::SV::IsBOOL and TRUE came with 5.38, the booleans with 5.36.

int
sv_bool(addr)
    UV addr
  PREINIT:
    SV * const sv = INT2PTR(SV*, addr);
  CODE:
    RETVAL = (sv && SvIsBOOL(sv)) ? (SvTRUE_nomg(sv) ? 1 : 2) : 0;
  OUTPUT:
    RETVAL

#endif

#ifdef BL_COMPILE_HOOKS

void
compile_hooks(on)
    int on
  PPCODE:
    bl_compile_hooks(aTHX_ on);

# The charnames the regex compiler resolved for the regexp of a PMOP
# (is_op) or for a REGEXP, a copy of the one of its qr op: name, value, ...

void
re_charnames(addr, is_op)
    UV addr
    int is_op
  PREINIT:
    REGEXP *rx;
    SV **svp = NULL;
  PPCODE:
    rx = bl_cn_calls ? bl_addr_rx(aTHX_ addr, is_op) : NULL;
    while (rx && !(svp = hv_fetch(bl_cn_calls, (char*)&rx, sizeof(rx), 0)))
        rx = ReANY(rx)->mother_re;
    if (svp) {
        AV * const av = (AV*)*svp;
        SSize_t i;
        EXTEND(SP, AvFILLp(av) + 1);
        for (i = 0; i <= AvFILLp(av); i++)
            PUSHs(sv_2mortal(newSVsv(AvARRAY(av)[i])));
    }

#endif

#ifdef BL_CODE_BLOCKS

# The code blocks of such a regexp: the offsets of the start and the end in
# the pattern, and a reference to the qr object with the block or undef.
# Without the offsets if it is not the regexp of a qr.

void
re_code_blocks(addr, is_op)
    UV addr
    int is_op
  PREINIT:
    REGEXP *rx;
  PPCODE:
    rx = bl_addr_rx(aTHX_ addr, is_op);
    if (rx && RX_ENGINE(rx) == &PL_core_reg_engine) {
        RXi_GET_DECL(ReANY(rx), ri);
        if (ri && !ri->code_blocks && ri->data) {
            /* only a qr has the list: the blocks in the data of the program */
            U32 i;
            for (i = 0; i < ri->data->count; i++) {
                const U8 what = ri->data->what[i];
                if (what != 'r' && what != 'l' && what != 'L')
                    continue;
                EXTEND(SP, 3);
                mPUSHu(0);
                mPUSHu(0);
                PUSHs(what == 'r'
                      ? sv_2mortal(newRV_inc((SV*)ri->data->data[i]))
                      : &PL_sv_undef);
                if (what == 'r')
                    i++;	/* its op */
            }
        }
        else if (ri && ri->code_blocks) {
            int i;
            EXTEND(SP, 3 * BL_RI_CB_COUNT(ri));
            for (i = 0; i < BL_RI_CB_COUNT(ri); i++) {
                const struct reg_code_block * const cb = &BL_RI_CB(ri)[i];
                mPUSHu(cb->start);
                mPUSHu(cb->end);
                PUSHs(cb->src_regex
                      ? sv_2mortal(newRV_inc((SV*)cb->src_regex))
                      : &PL_sv_undef);
            }
        }
    }

#endif


# Local variables:
#   c-indent-level: 4
# End:
# vim: expandtab shiftwidth=4:
