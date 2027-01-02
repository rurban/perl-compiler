typedef char *pvcontents;
typedef char *strconst;
typedef U32 PV; /* hack */
typedef char *op_tr_array;
typedef int comment_t;
typedef SV *svindex;
typedef OP *opindex;
typedef char *pvindex;
/*typedef HEK *hekindex;*/
typedef IV IV64;
#if PERL_VERSION < 13
typedef U16 pmflags;
#else
typedef U32 pmflags;
#endif
#if PERL_VERSION < 10
typedef U32 SVTYPE_t;
#else
typedef svtype SVTYPE_t;
#endif

static int force = 0;
/* need to swab bytes to the target byteorder */
static int bget_swab = 0;


#if (PERL_VERSION <= 8) && (PERL_SUBVERSION < 8)
#include "ppport.h"
#endif
#ifndef PERL_STATIC_INLINE
# define PERL_STATIC_INLINE static
#endif

#ifndef GvGP_set
#  define GvGP_set(gv,gp)   (GvGP(gv) = (gp))
#endif
/* cperl optims */
#ifndef strEQc
/* the buffer ends with \0, includes comparison of the \0.
   better than strEQ as it uses memcmp, word-wise comparison. */
#  define strEQc(s, c) memEQ(s, ("" c ""), sizeof(c))
#  define strNEc(s, c) memNE(s, ("" c ""), sizeof(c))
#endif

#define BGET_FREAD(argp, len, nelem)	\
	 bl_read(bstate->bs_fdata,(char*)(argp),(len),(nelem))
#define BGET_FGETC() bl_getc(bstate->bs_fdata)

#define BGET_U8(arg) STMT_START {					\
	const int _arg = BGET_FGETC();					\
	if (_arg < 0) {							\
	    Perl_croak(aTHX_						\
		       "EOF or error while trying to read 1 byte for U8"); \
	}								\
	arg = (U8) _arg;						\
    } STMT_END

/* with platform conversion from bl_header. */
#define BGET_U16(arg)	STMT_START {					\
	BGET_OR_CROAK(arg, U16);					\
        if (bget_swab) {arg=_swab_16_(arg);}				\
    } STMT_END
#define BGET_I32(arg)	STMT_START {					\
	BGET_OR_CROAK(arg, U32);					\
	if (bget_swab) {arg=_swab_32_(arg);}				\
    } STMT_END
#define BGET_U32(arg)	STMT_START {					\
	BGET_OR_CROAK(arg, U32);					\
	if (bget_swab) {arg=_swab_32_(arg);}				\
    } STMT_END
#define BGET_IV(arg) STMT_START {				        \
	if (BGET_FREAD(&arg, bl_header.ivsize, 1) < 1) {		\
	    Perl_croak(aTHX_						\
		       "EOF or error while trying to read %d bytes for %s", \
		       bl_header.ivsize, "IV");				\
	}								\
	if (bl_header.ivsize != IVSIZE) {				\
	    Perl_warn(aTHX_						\
		       "Different IVSIZE: .plc %d, perl %d", 		\
		      bl_header.ivsize, IVSIZE);			\
	}								\
	if (bget_swab) {arg = _swab_iv_(arg, IVSIZE);}			\
    } STMT_END
/*
 * In the following, sizeof(IV)*4 is just a way of encoding 32 on 64-bit-IV
 * machines such that 32-bit machine compilers don't whine about the shift
 * count being too high even though the code is never reached there.
 */
#define BGET_IV64(arg) STMT_START {			\
	U32 hi, lo;					\
	BGET_U32(hi);					\
	BGET_U32(lo);					\
	if (bget_swab) { U32 tmp=hi; hi=lo; lo=tmp; }	\
	if (sizeof(IV) == 8) {				\
	    arg = ((IV)hi << (sizeof(IV)*4) | (IV)lo);	\
	} else if (((I32)hi == -1 && (I32)lo < 0)	\
		 || ((I32)hi == 0 && (I32)lo >= 0)) {	\
	    arg = (I32)lo;				\
	}						\
	else {						\
	    bstate->bs_iv_overflows++;			\
	    arg = 0;					\
	}						\
    } STMT_END

#define BGET_PADOFFSET(arg)	STMT_START {                            \
        BGET_OR_CROAK(arg, PADOFFSET);                                  \
        if (bget_swab) {                                                \
            arg=(sizeof(PADOFFSET)==4)?_swab_32_(arg):_swab_64_(arg); }	\
    } STMT_END

#define BGET_long(arg) STMT_START {				        \
	if (BGET_FREAD(&arg, bl_header.longsize, 1) < 1) {		\
	    Perl_croak(aTHX_						\
		       "EOF or error while trying to read %d bytes for %s", \
		       bl_header.ivsize, "IV");				\
	}								\
	if (bget_swab) { arg = _swab_iv_(arg, bl_header.longsize); }	\
	if (bl_header.longsize != LONGSIZE) {				\
	    Perl_warn(aTHX_						\
		      "Different LONGSIZE .plc %d, perl %d",		\
		      bl_header.longsize, LONGSIZE);			\
	}								\
    } STMT_END

/* svtype is an enum of 16 values. 32bit or 16bit? */
#define BGET_svtype(arg)	STMT_START {	       			\
    BGET_OR_CROAK(arg, svtype);						\
    if (bget_swab) {arg = _swab_iv_(arg, sizeof(svtype))}               \
    } STMT_END

#define BGET_OR_CROAK(arg, type) STMT_START {				\
	if (BGET_FREAD(&arg, sizeof(type), 1) < 1) {			\
	    Perl_croak(aTHX_						\
		       "EOF or error while trying to read %lu bytes for %s", \
		       (unsigned long)sizeof(type), STRINGIFY(type));   \
	}								\
    } STMT_END

#define BGET_PV(arg)	STMT_START {					\
	BGET_U32(arg);							\
	if (arg) {							\
            New(666, bstate->bs_pv.pv, (U32)arg, char);                 \
	    bl_read(bstate->bs_fdata, bstate->bs_pv.pv, (U32)arg, 1);   \
	    bstate->bs_pv.len = (U32)arg;				\
	    bstate->bs_pv.cur = (U32)arg - 1;			        \
	} else {							\
	    bstate->bs_pv.pv = 0;					\
	    bstate->bs_pv.len = 0;					\
	    bstate->bs_pv.cur = 0;					\
	}								\
    } STMT_END

#ifdef BYTELOADER_LOG_COMMENTS
#  define BGET_comment_t(arg) \
    STMT_START {							\
	char buf[1024];							\
	int i = 0;							\
	do {								\
	    arg = BGET_FGETC();						\
	    buf[i++] = (char)arg;					\
	} while (arg != '\n' && arg != EOF);				\
	buf[i] = '\0';							\
	PerlIO_printf(PerlIO_stderr(), "%s", buf);			\
    } STMT_END
#else
#  define BGET_comment_t(arg) \
	do { arg = BGET_FGETC(); } while (arg != '\n' && arg != EOF)
#endif

/* The pv of an op, the table of tr or the label of a loop exit, is freed by
   op_clear with PerlMemShared_free since 5.10: not the memory of New. With
   PERL_TRACK_MEMPOOL, as of DEBUGGING with ithreads, that one has a header:
   free(): invalid pointer when the ops are freed at the end. And with
   PERL_IMPLICIT_SYS it is of another heap. */
#if PERL_VERSION >= 10
#define BGET_op_tr_array(arg) do {			\
	unsigned short *ary, len;			\
	BGET_U16(len);					\
	ary = (unsigned short*)PerlMemShared_malloc(len * sizeof(unsigned short)); \
	BGET_FREAD(ary, sizeof(unsigned short), len);	\
	arg = (char *) ary;				\
    } while (0)
#define BSET_op_pv(o, arg) STMT_START {					\
	char *bl_pv = NULL;						\
	if (arg) {							\
	    bl_pv = (char*)PerlMemShared_malloc(bstate->bs_pv.len);	\
	    Copy(arg, bl_pv, bstate->bs_pv.len, char);			\
	    Safefree(bstate->bs_pv.pv);					\
	    bstate->bs_pv.pv = NULL;					\
	}								\
	cPVOPx(o)->op_pv = bl_pv;					\
    } STMT_END
#else
#define BGET_op_tr_array(arg) do {			\
	unsigned short *ary, len;			\
	BGET_U16(len);					\
	New(666, ary, len, unsigned short);		\
	BGET_FREAD(ary, sizeof(unsigned short), len);	\
	arg = (char *) ary;				\
    } while (0)
#define BSET_op_pv(o, arg)	(cPVOPx(o)->op_pv = arg)
#endif

#define BGET_pvcontents(arg)	arg = bstate->bs_pv.pv
/* read until \0. optionally limit the max stringsize for buffer overflow attempts */
#define BGET_strconst(arg, maxsize) STMT_START {	\
	char *end = NULL; 				\
        if (maxsize) { end = PL_tokenbuf+maxsize; }	\
	for (arg = PL_tokenbuf;				\
	     (*arg = BGET_FGETC()) && (maxsize ? arg<end : 1);	\
	    arg++) /* nothing */;			\
	arg = PL_tokenbuf;				\
    } STMT_END

#define BGET_NV(arg) STMT_START {	\
	char *str;			\
	BGET_strconst(str,80);		\
	arg = Atof(str);		\
    } STMT_END

#define BGET_objindex(arg, type) STMT_START {	\
	BGET_U32(ix);				\
	arg = (type)bstate->bs_obj_list[ix];	\
    } STMT_END
#define BGET_svindex(arg) BGET_objindex(arg, svindex)
#define BGET_opindex(arg) BGET_objindex(arg, opindex)
/*#define BGET_hekindex(arg) BGET_objindex(arg, hekindex)*/
#define BGET_pvindex(arg) STMT_START {			\
	BGET_objindex(arg, pvindex);			\
	arg = arg ? savepv(arg) : arg;			\
    } STMT_END
/* old bytecode compiler only had U16, new reads U32 since 5.13 */
#define BGET_pmflags(arg) STMT_START {			\
        if (strncmp(bl_header.version,"0.07",4)>=0) {	\
	  if (strncmp(bl_header.perlversion,"5.013",5)>=0) {	\
		BGET_U32(arg);				\
	    } else {					\
		BGET_U16(arg);				\
	    }						\
        } else {					\
            BGET_U16(arg);				\
	}						\
  } STMT_END

#define BSET_ldspecsv(sv, arg) STMT_START {				\
	if(arg >= sizeof(specialsv_list) / sizeof(specialsv_list[0])) {	\
	    Perl_croak(aTHX_ "Out of range special SV number %d", arg);	\
	}								\
	sv = specialsv_list[arg];					\
    } STMT_END

#define BSET_ldspecsvx(sv, arg) STMT_START {	\
	BSET_ldspecsv(sv, arg);			\
	BSET_OBJ_STOREX(sv);			\
    } STMT_END

#define BSET_stpv(pv, arg) STMT_START {		\
	BSET_OBJ_STORE(pv, arg);		\
	SAVEFREEPV(pv);				\
    } STMT_END
				    
#define BSET_sv_refcnt_add(svrefcnt, arg)	svrefcnt += arg
#define BSET_gp_refcnt_add(gprefcnt, arg)	gprefcnt += arg
/* *alias = *glob; The count of the shared GP is the saved one, with the
   alias. The own GP of the alias is freed. */
#define BSET_gp_share(sv, arg) STMT_START {	\
	if (GvGP((GV*)sv) != GvGP((GV*)arg)) {	\
	    if (GvGP((GV*)sv))			\
		GvGP((GV*)sv)->gp_refcnt = 1;	\
	    gp_free((GV*)sv);			\
	    GvGP_set(sv, GvGP((GV*)arg));	\
	}					\
    } STMT_END

/* New GV's are stored as HE+HEK, which is alloc'ed anew */ 
/* $# and $* croak as scalars since 5.30 and warn as not supported since
   5.10: the compiler did so already. @# and @* are valid, $#[0] is of @# */
#define BL_GV_NOSCALAR(name)                                            \
    (PERL_VERSION >= 10 && (strEQ(name, "#") || strEQ(name, "*")        \
                            || strEQ(name, "main::#") || strEQ(name, "main::*")))
/* A name with a unicode character is written as UTF-8. Without SVf_UTF8 its
   glob or stash got the name of these bytes, and was not found by the
   program: use base 'Class' found an empty package, methods were missing. */
#if PERL_VERSION >= 16
PERL_STATIC_INLINE U32
bl_name_utf8(const char *name)
{
    const U8 *s = (const U8*)name;
    while (*s && *s < 0x80)
        s++;
    return (*s && is_utf8_string((const U8*)name, strlen(name))) ? SVf_UTF8 : 0;
}
/* the same for a name with its length, which may contain a NUL */
PERL_STATIC_INLINE U32
bl_name_utf8n(const char *name, STRLEN len)
{
    const U8 *s = (const U8*)name;
    const U8 * const e = s + len;
    while (s < e && *s < 0x80)
        s++;
    return (s < e && is_utf8_string((const U8*)name, len)) ? SVf_UTF8 : 0;
}
#define BSET_gv_fetchpv(sv, arg)	sv = (SV*)gv_fetchpvn_flags(savepv(arg), strlen(arg), \
                                            GV_ADD|bl_name_utf8(arg),       \
                                            BL_GV_NOSCALAR(arg) ? SVt_PVGV : SVt_PV)
#else
#define bl_name_utf8(name) 0
#define bl_name_utf8n(name, len) 0
#define BSET_gv_fetchpv(sv, arg)	sv = (SV*)gv_fetchpv(savepv(arg), GV_ADD, \
                                            BL_GV_NOSCALAR(arg) ? SVt_PVGV : SVt_PV)
#endif
/* The glob of a file, main::_<name, is no name to parse: its entry in the
   main stash, as gv_fetchfile. A ' or :: in the file name was taken as a
   package separator, and caller returned the rest of the name:
   #line 53 "...God's future draws nigh". */
#define BL_GV_IS_FILE(name, len) \
    ((len) > 8 && memEQ(name, "main::_<", 8))
#define BSET_gv_fetchpvx(sv, arg) STMT_START {	\
	if (BL_GV_IS_FILE(arg, strlen(arg)))	\
	    sv = (SV*)gv_fetchfile(arg + 8);	\
	else					\
	    BSET_gv_fetchpv(sv, arg);		\
	BSET_OBJ_STOREX(sv);			\
    } STMT_END
#define BSET_gv_fetchpvn_flags(sv, arg) STMT_START {	 \
        int flags = (arg & 0xff80) >> 7; SVTYPE_t type = (SVTYPE_t)(arg & 0x7f); \
	if (BL_GV_IS_FILE(bstate->bs_pv.pv, bstate->bs_pv.cur))		\
	    sv = (SV*)gv_fetchfile_flags(bstate->bs_pv.pv + 8, bstate->bs_pv.cur - 8, 0); \
	else								\
	    sv = (SV*)gv_fetchpvn_flags(bstate->bs_pv.pv, bstate->bs_pv.cur, \
               flags|bl_name_utf8n(bstate->bs_pv.pv, bstate->bs_pv.cur), type); \
	BSET_OBJ_STOREX(sv);				 \
    } STMT_END
/* the stash with the name of the preceding newpv, which may contain a NUL */
#define BSET_gv_stashpvn(sv) STMT_START {			 \
	sv = (SV*)gv_stashpvn(bstate->bs_pv.pv, bstate->bs_pv.cur, \
               GV_ADD|bl_name_utf8n(bstate->bs_pv.pv, bstate->bs_pv.cur)); \
	BSET_OBJ_STOREX(sv);				 \
    } STMT_END

#define BSET_gv_stashpv(sv, arg)	sv = (SV*)gv_stashpvn(arg, strlen(arg), GV_ADD|bl_name_utf8(arg))
#define BSET_gv_stashpvx(sv, arg) STMT_START {	\
	BSET_gv_stashpv(sv, arg);		\
	BSET_OBJ_STOREX(sv);			\
    } STMT_END

#ifdef PERL_MAGIC_TYPE_READONLY_ACCEPTABLE
#define BSET_sv_magic(sv, arg)	 STMT_START {	  \
      if (SvREADONLY(sv) && !PERL_MAGIC_TYPE_READONLY_ACCEPTABLE(arg)) { \
        SvREADONLY_off(sv);                                       \
        sv_magic(sv, Nullsv, arg, 0, 0);                          \
        SvREADONLY_on(sv);                                        \
      } else {                                                    \
        sv_magic(sv, Nullsv, arg, 0, 0);                          \
      }                                                           \
    } STMT_END
#else
#define BSET_sv_magic(sv, arg)	 STMT_START {	  \
      if (SvREADONLY(sv)) {			  \
        SvREADONLY_off(sv);			  \
        sv_magic(sv, Nullsv, arg, 0, 0);          \
        SvREADONLY_on(sv);                        \
      } else {                                    \
        sv_magic(sv, Nullsv, arg, 0, 0);          \
      }                                           \
    } STMT_END
#endif
/* mg_name was previously called mg_pv. we keep the new name and the old index */
#define BSET_mg_name(mg, arg)	mg->mg_ptr = arg; mg->mg_len = bstate->bs_pv.cur
#define BSET_mg_namex(mg, arg)			\
	(mg->mg_ptr = (char*)SvREFCNT_inc((SV*)arg),	\
	 mg->mg_len = HEf_SVKEY)
#define BSET_xmg_stash(sv, arg) *(SV**)&(((XPVMG*)SvANY(sv))->xmg_stash) = (arg)
#define BSET_sv_upgrade(sv, arg)	(void)SvUPGRADE(sv, (SVTYPE_t)arg)
#define BSET_xrv(sv, arg) SvRV_set(sv, arg)
#define BSET_xpv(sv)	do {	\
	SvPV_set(sv, bstate->bs_pv.pv);	\
	SvCUR_set(sv, bstate->bs_pv.cur);	\
	SvLEN_set(sv, bstate->bs_pv.len);	\
    } while (0)
#if PERL_VERSION > 8
/* A utf8 shared hash key has a negative length, else the hek is one of the
   bytes: a constant hash key lost its utf8 flag with 5.44, as the hash
   stores this hek. As newSVpvn_share, which downgrades a key within latin1.
   The compiler does this only for the hek of a string, not its COW buffer. */
#define BSET_xpvshared(sv)	do {					\
        U32 hash;							\
        HEK *hek;                                                       \
        PERL_HASH(hash, bstate->bs_pv.pv, bstate->bs_pv.cur);	\
        hek = share_hek(bstate->bs_pv.pv,                               \
                 SvUTF8(sv) ? -(I32)bstate->bs_pv.cur : (I32)bstate->bs_pv.cur, hash); \
        SvPV_set(sv, HEK_KEY(hek));                                     \
	SvCUR_set(sv, HEK_LEN(hek));					\
        if (!HEK_UTF8(hek)) SvUTF8_off(sv);                             \
	SvLEN_set(sv, 0);						\
    } while (0)
#else
#define BSET_xpvshared(sv) BSET_xpv(sv)
#endif
#define BSET_xpv_cur(sv, arg) SvCUR_set(sv, arg)
#define BSET_xpv_len(sv, arg) SvLEN_set(sv, arg)
#define BSET_xiv(sv, arg) SvIV_set(sv, arg)
#define BSET_xnv(sv, arg) SvNV_set(sv, arg)

#define BSET_av_extend(sv, arg)	av_extend((AV*)sv, arg)

#define BSET_av_push(sv, arg)	av_push((AV*)sv, arg)
#define BSET_av_pushx(sv, arg)	(AvARRAY(sv)[++AvFILLp(sv)] = arg)
/* cperl #14: my int @a. Converts the pushed values */
#ifdef AvNATIVE
#define BSET_av_native(sv, arg)	av_make_native((AV*)sv, arg)
#else
#define BSET_av_native(sv, arg)	\
    Perl_croak(aTHX_ "No native arrays in this perl")
#endif
static void bl_hv_store(pTHX_ HV *hv, const char *key, I32 klen, SV *val);
#define BSET_hv_store(sv, arg)                                          \
    STMT_START {                                                        \
      const bool ro = cBOOL(SvREADONLY(sv));                            \
      if (ro) SvREADONLY_off(sv);                                       \
      bl_hv_store(aTHX_ (HV*)(sv), bstate->bs_pv.pv, (I32)bstate->bs_pv.cur, arg); \
      if (ro) SvREADONLY_on(sv);                                        \
    } STMT_END
#define BSET_hv_store_utf8(sv, arg)                                     \
    STMT_START {                                                        \
      const bool ro = cBOOL(SvREADONLY(sv));                            \
      if (ro) SvREADONLY_off(sv);                                       \
      bl_hv_store(aTHX_ (HV*)(sv), bstate->bs_pv.pv, -(I32)bstate->bs_pv.cur, arg); \
      if (ro) SvREADONLY_on(sv);                                        \
    } STMT_END
#define BSET_pv_free(sv)	Safefree(sv.pv)

/* ignore backref and refcount checks */
#if PERL_VERSION > 16 && defined(CvGV_set)
/* The sub of a glob points back to it with a weak reference, a backref of
   the glob, not counted. Once both pointers are loaded, in any order, let
   cvgv_set add it: a deleted glob gives its sub an anon glob then. With
   the uncounted CVf_CVGV_RC of before the glob was freed twice. */
PERL_STATIC_INLINE void
bl_cvgv_weak(pTHX_ CV *cv, GV *gv) {
    /* also a format: with the weak reference to the glob of a format in
       a sub, cv_undef died with panic: del_backref, svp=0 */
    if (!cv || !gv || (SvTYPE((SV*)cv) != SVt_PVCV && SvTYPE((SV*)cv) != SVt_PVFM)
        || SvTYPE((SV*)gv) != SVt_PVGV || !isGV_with_GP(gv) || !GvGP(gv)
        || (GvCV(gv) != cv && GvFORM(gv) != cv))
        return;
# ifdef CvNAMED
    if (CvNAMED(cv))
        return;
# endif
    if (SvANY(cv)->xcv_gv_u.xcv_gv != gv || CvCVGV_RC(cv))
        return;
    SvANY(cv)->xcv_gv_u.xcv_gv = NULL;
    Perl_cvgv_set(aTHX_ cv, gv);
}
# define BSET_xcv_gv(sv, arg)	STMT_START {                          \
        (SvANY((CV*)bstate->u.bs_sv))->xcv_gv_u.xcv_gv = (GV*)arg;      \
        bl_cvgv_weak(aTHX_ (CV*)bstate->u.bs_sv, (GV*)arg);             \
    } STMT_END
/* The alias of an XSUB, *alias = \&POSIX::ceil, is saved as a stub with the
   glob of the XSUB, which pp_entersub calls. When its module is loaded
   already the glob gets the XSUB itself, as the program had it: with the
   stub defined &alias was false. */
PERL_STATIC_INLINE CV *
bl_xsub_alias(pTHX_ CV *cv, GV *gv) {
    GV *xgv;
    /* the stub has CVf_ISXSUB of the XSUB, but no function. A blessed sub,
       bless \&alias, "Obj", stays the stub, which is the object. */
    if (!cv || SvTYPE((SV*)cv) != SVt_PVCV || SvOBJECT((SV*)cv) || SvMAGICAL((SV*)cv)
        || (CvISXSUB(cv) ? CvXSUB(cv) != NULL : CvROOT(cv) != NULL))
        return cv;
# ifdef CvNAMED
    if (CvNAMED(cv))
        return cv;
# endif
    xgv = SvANY(cv)->xcv_gv_u.xcv_gv;
    if (!xgv || xgv == gv || SvTYPE((SV*)xgv) != SVt_PVGV || !isGV_with_GP(xgv)
        || !GvGP(xgv) || !GvCV(xgv) || GvCV(xgv) == cv || !CvISXSUB(GvCV(xgv)))
        return cv;
    return (CV*)SvREFCNT_inc_simple_NN((SV*)GvCV(xgv));
}
# define BSET_gp_cv(sv, arg)	STMT_START {                          \
        CV * const bl_cv = bl_xsub_alias(aTHX_ (CV*)arg, (GV*)bstate->u.bs_sv); \
        GvCV_set(bstate->u.bs_sv, bl_cv);                               \
        bl_cvgv_weak(aTHX_ bl_cv, (GV*)bstate->u.bs_sv);                \
    } STMT_END
# define BSET_gp_form(sv, arg)	STMT_START {                          \
        GvFORM((GV*)bstate->u.bs_sv) = (CV*)arg;                        \
        bl_cvgv_weak(aTHX_ (CV*)arg, (GV*)bstate->u.bs_sv);             \
    } STMT_END
#else
# if PERL_VERSION > 13
#  define BSET_xcv_gv(sv, arg)	((SvANY((CV*)bstate->u.bs_sv))->xcv_gv = (GV*)arg)
# else
#  define BSET_xcv_gv(sv, arg)	(*(SV**)&CvGV(bstate->u.bs_sv) = arg)
# endif
#endif
#ifndef BSET_gp_form
# define BSET_gp_form(sv, arg)	(*(SV**)&GvFORM(bstate->u.bs_sv) = arg)
#endif
#ifndef BSET_gp_cv
# if PERL_VERSION > 13 || defined(GvCV_set)
#  define BSET_gp_cv(sv, arg)	GvCV_set(bstate->u.bs_sv, (CV*)arg)
# else
#  define BSET_gp_cv(sv, arg)	(*(SV**)&GvCV(bstate->u.bs_sv) = arg)
# endif
#endif
/* A sub as stash entry, since 5.22 a reference to it without a glob. A
   BEGIN block which is run again while the program is loaded may have made
   the glob already: BEGIN { eval 'sub f { g() }' } for a sub g defined
   before it. The ops of f have this glob, so it gets the sub: as new stash
   entry the reference left them a glob without sub, Undefined subroutine
   &main::g. The reference to an XSUB of another glob, BEGIN { $main::{u}
   = \&List::Util::max }, is one to its stub: to the XSUB, when loaded. */
static void
bl_hv_store(pTHX_ HV *hv, const char *key, I32 klen, SV *val)
{
#if PERL_VERSION >= 22
    if (val && SvROK(val) && SvTYPE(SvRV(val)) == SVt_PVCV && HvNAME_get(hv)) {
        SV ** const svp = hv_fetch(hv, key, klen, 0);
# if PERL_VERSION > 16 && defined(CvGV_set)
        CV * const stub = (CV*)SvRV(val);
        CV * const xsub = bl_xsub_alias(aTHX_ stub, NULL);
        if (xsub != stub)	/* the stub stays, as loaded object */
            SvRV_set(val, (SV*)xsub);
# endif
        if (svp && *svp && isGV_with_GP(*svp)) {
            GV * const gv = (GV*)*svp;
            CV * const old = GvCV(gv);
            if (old != (CV*)SvRV(val)) {
                GvCV_set(gv, (CV*)SvREFCNT_inc_simple_NN(SvRV(val)));
                GvCVGEN(gv) = 0;
                SvREFCNT_dec(old);
                mro_method_changed_in(hv);
            }
            return;
        }
    }
#endif
    (void)hv_store(hv, key, klen, val, 0);
}
#if PERL_VERSION > 13 || defined(CvSTASH_set)
# define BSET_xcv_stash(sv, arg)	(CvSTASH_set((CV*)bstate->u.bs_sv, (HV*)arg))
#else
# define BSET_xcv_stash(sv, arg)	(*(SV**)&CvSTASH(bstate->u.bs_sv) = arg)
#endif

#ifndef GvCV_set
#  define GvCV_set(gv,cv)   (GvCV(gv) = (cv))
#endif

#ifdef USE_ITHREADS

/* Copied after the code in newPMOP().
   Since 5.13d PM_SETRE(op, NULL) fails
 */
#if (PERL_VERSION >= 11)
/* As newPMOP(): a new PL_regex_pad slot for each PMOP. Slot 0 is the
   list of the free offsets, which PM_SETRE with offset 0 overwrote, and
   op_clear() failed with "Modification of a read-only value" [cperl #438] */
#define BSET_pregcomp(o, arg)						\
    STMT_START {                                                        \
      if (!cPMOPx(o)->op_pmoffset) {					\
        av_push(PL_regex_padav, &PL_sv_undef);				\
        cPMOPx(o)->op_pmoffset = AvFILLp(PL_regex_padav);		\
        PL_regex_pad = AvARRAY(PL_regex_padav);				\
      }									\
      if (arg) {							\
        REGEXP *bl_rx;							\
        /* the length of the pv: a pattern may contain a NUL */		\
        BL_REGCOMP(newSVpvn_flags(arg, bstate->bs_pv.cur, bl_pat_utf8), BL_PMFLAGS_RX(o), bl_rx); \
        PM_SETRE(cPMOPx(o), bl_rx);					\
      }									\
      bl_pm_once(aTHX_ cPMOPx(o));					\
    } STMT_END
#endif
#if (PERL_VERSION >= 10) && (PERL_VERSION < 11)
/* see op.c:newPMOP
 * Must use a SV now. build it on the fly from the given pv. 
 * TODO: 5.11 could use newSVpvn_flags with SVf_TEMP
 * PM_SETRE adjust no PL_regex_pad, so repoint manually.
 */
#define BSET_pregcomp(o, arg)						\
    STMT_START {                                                        \
        SV* repointer;                                                  \
	REGEXP* rx = arg                                                \
            ? CALLREGCOMP(newSVpvn(arg, strlen(arg)), cPMOPx(o)->op_pmflags) \
            : Null(REGEXP*);                                            \
        if(av_len((AV*)PL_regex_pad[0]) > -1) {                         \
            repointer = av_pop((AV*)PL_regex_pad[0]);                   \
            cPMOPx(o)->op_pmoffset = SvIV(repointer);                   \
            SvREPADTMP_off(repointer);                                  \
            sv_setiv(repointer, PTR2IV(rx));                            \
        } else {                                                        \
            repointer = newSViv(PTR2IV(rx));                            \
            av_push(PL_regex_padav, SvREFCNT_inc(repointer));           \
            cPMOPx(o)->op_pmoffset = av_len(PL_regex_padav);            \
            PL_regex_pad = AvARRAY(PL_regex_padav);                     \
        }                                                               \
    } STMT_END
#endif
/* 5.8 and earlier had no PM_SETRE, so repoint manually */
#if (PERL_VERSION > 7) && (PERL_VERSION < 10)
#define BSET_pregcomp(o, arg)                   \
    STMT_START {                                \
        SV* repointer;                          \
	REGEXP* rx = arg                                                \
	    ? CALLREGCOMP(aTHX_ arg, arg + bstate->bs_pv.cur, cPMOPx(o)) \
	    : Null(REGEXP*);                                            \
        if(av_len((AV*)PL_regex_pad[0]) > -1) {                         \
            repointer = av_pop((AV*)PL_regex_pad[0]);                   \
            cPMOPx(o)->op_pmoffset = SvIV(repointer);                   \
            SvREPADTMP_off(repointer);                                  \
            sv_setiv(repointer, PTR2IV(rx));                            \
        } else {                                                        \
            repointer = newSViv(PTR2IV(rx));                            \
            av_push(PL_regex_padav, SvREFCNT_inc(repointer));           \
            cPMOPx(o)->op_pmoffset = av_len(PL_regex_padav);            \
            PL_regex_pad = AvARRAY(PL_regex_padav);                     \
        }                                                               \
    } STMT_END

#endif

#else /* ! USE_ITHREADS */

#if (PERL_VERSION >= 8) && (PERL_VERSION < 10)
/* PM_SETRE only since 5.8 */
#define BSET_pregcomp(o, arg) \
    STMT_START {                        \
	(((PMOP*)o)->op_pmregexp = (arg \
            ? CALLREGCOMP(aTHX_ arg, arg + bstate->bs_pv.cur, cPMOPx(o)) \
            : Null(REGEXP*)));          \
    } STMT_END
#endif
#if (PERL_VERSION >= 10)
#define BSET_pregcomp(o, arg)				\
    STMT_START {					\
      if (arg) {					\
        REGEXP *bl_rx;					\
        /* the length of the pv: split(" \0 ", $s) found no " " */ \
        BL_REGCOMP(newSVpvn_flags(arg, bstate->bs_pv.cur, bl_pat_utf8), BL_PMFLAGS_RX(o), bl_rx); \
        PM_SETRE((PMOP*)(o), bl_rx);			\
      }							\
      bl_pm_once(aTHX_ (PMOP*)(o));			\
    } STMT_END
#endif

#endif /* USE_ITHREADS */

#if PERL_VERSION < 8
#define BSET_pregcomp(o, arg)	    \
    ((PMOP*)o)->op_pmregexp = arg   \
        ? CALLREGCOMP(aTHX_ arg, arg + bstate->bs_pv.cur, ((PMOP*)o)) : 0
#endif

/* A utf8 pattern is compiled as such: m/(?<name>abc)/ with a unicode name
   died with Group name must start with a non-digit word character. */
static U32 bl_pat_utf8 = 0;
#define BSET_pregcomp_utf8(o, arg) STMT_START {	\
	bl_pat_utf8 = SVf_UTF8;			\
	BSET_pregcomp(o, arg);			\
	bl_pat_utf8 = 0;			\
    } STMT_END

/* A match-once pattern, m?pat?, is registered with its stash, in the
   symtab magic as toke.c does it: for reset. Without this reset; did
   not reset them, the pattern matched only once. */
static void
bl_pm_once(pTHX_ PMOP *pm)
{
#if defined(PMf_ONCE) && defined(PERL_MAGIC_symtab) && defined(PmopSTASH) && (PERL_VERSION >= 10)
    HV * const stash = (pm->op_pmflags & PMf_ONCE) ? PmopSTASH(pm) : NULL;
    if (stash) {
        MAGIC *mg = mg_find((const SV*)stash, PERL_MAGIC_symtab);
        U32 elements;
        if (!mg)
            mg = sv_magicext((SV*)stash, 0, PERL_MAGIC_symtab, 0, 0, 0);
        elements = mg->mg_len / sizeof(PMOP**);
        Renewc(mg->mg_ptr, elements + 1, PMOP*, char);
        ((PMOP**)mg->mg_ptr)[elements++] = pm;
        mg->mg_len = elements * sizeof(PMOP**);
    }
#else
    PERL_UNUSED_ARG(pm);
#endif
}

/* The extflags of the compiler, but the flags of the optimizer are those
   of the regex compiled now. It may differ: \p{IsMine} with a sub which is
   defined later. The saved ones crashed in re_intuit_start without a
   check substr. */
#define BL_RX_OPTFLAGS (RXf_USE_INTUIT|RXf_INTUIT_TAIL|RXf_CHECK_ALL)
#define BSET_op_reflags(extflags, arg)	\
    extflags = ((arg) & ~BL_RX_OPTFLAGS) | ((extflags) & BL_RX_OPTFLAGS)

/* Only the regex flags of a PMOP are for the regex compiler. The others,
   as PMf_GLOBAL or PMf_CONST, are extflags there: RXf_USE_INTUIT of
   s/[^[:print:]]/./g without a check substr crashed in fbm_instr. Only
   the op_reflags of the compiler hid them, which is skipped as 0. */
#ifdef RXf_PMf_COMPILETIME
# define BL_PMFLAGS_RX(o) (cPMOPx(o)->op_pmflags & RXf_PMf_COMPILETIME)
#else
# define BL_PMFLAGS_RX(o) cPMOPx(o)->op_pmflags
#endif

/* A literal pattern with a code block, (?{ }) or (??{ }), is compiled again
   from its source: allowed as with use re "eval", it is no run-time pattern.
   A \N{name} left in the pattern, as with m'\N{name}', is resolved by the
   regex compiler with the charnames handler of %^H: pregcomp_hh gives the
   one of its statement for the next pattern of the op. Such a pattern is
   compiled at the end, when the module of the handler is loaded: until
   then the op has a pattern which never matches, freed here. The handler
   of a module is given by its name. */
static HV *bl_pat_hh = NULL;
/* A user-defined property \p{IsMine} is a sub of the package of the
   pattern, PL_curstash when it is compiled: pregcomp_stash gives it for
   the next pattern. */
static HV *bl_pat_stash = NULL;
#define BSET_pregcomp_stash(o, arg)	bl_pat_stash = (HV*)(arg)
static void
bl_pregcomp_hh(pTHX_ PMOP *pm, HV *hh)
{
    REGEXP * const old = PM_GETRE(pm);
    if (old)
        ReREFCNT_dec(old);
    bl_pat_hh = hh;
    if (hh) {
        SV ** const svp = hv_fetchs(hh, "charnames", 0);
        if (svp && SvPOK(*svp) && !SvROK(*svp)) {
            CV * const cv = get_cv(SvPVX_const(*svp), 0);
            if (cv)
                (void)hv_stores(hh, "charnames", newRV_inc((SV*)cv));
        }
    }
}
#define BSET_pregcomp_hh(o, arg)	bl_pregcomp_hh(aTHX_ cPMOPx(o), (HV*)(arg))
/* The pattern is compiled from another text than its source, with each
   \N{name} as the regex compiler got it from the charnames handler at
   compile-time: pregcomp_src gives the source for the next pattern, which
   the regexp shows, as string and as part of another pattern. */
static SV *bl_pat_src = NULL;
#define BSET_pregcomp_src(o, arg) STMT_START {				\
	SvREFCNT_dec(bl_pat_src);					\
	bl_pat_src = newSVpvn(arg, bstate->bs_pv.cur);			\
    } STMT_END
static void
bl_rx_source(pTHX_ REGEXP *rx, STRLEN plen)
{
    SV * const src = bl_pat_src;
    bl_pat_src = NULL;
#if PERL_VERSION >= 28
    if (rx && SvTYPE(rx) == SVt_REGEXP && SvPOK(rx)) {
        const STRLEN pre = ReANY(rx)->pre_prefix;
        const STRLEN wlen = SvCUR(rx);
        if (wlen > pre + plen) {
            const STRLEN tail = wlen - pre - plen;	/* ")" or "\n)" */
            STRLEN slen;
            const char * const s = SvPV_const(src, slen);
            char * const p = sv_grow(MUTABLE_SV(rx), pre + slen + tail + 1);
            Move(p + pre + plen, p + pre + slen, tail + 1, char);
            Copy(s, p + pre, slen, char);
            SvCUR_set(rx, pre + slen + tail);
        }
    }
#else
    PERL_UNUSED_ARG(rx);
    PERL_UNUSED_ARG(plen);
#endif
    SvREFCNT_dec(src);
}
#ifdef HINT_RE_EVAL
# define BL_REGCOMP(pat, flags, rx) STMT_START {		\
	const U32 bl_hints = PL_hints;				\
	HV * const bl_hh = GvHV(PL_hintgv);			\
	HV * const bl_curstash = PL_curstash;			\
	HV * const bl_copstash = bl_pat_stash ? CopSTASH(&PL_compiling) : NULL; \
	PL_hints |= HINT_RE_EVAL;				\
	if (bl_pat_hh) {					\
	    GvHV(PL_hintgv) = bl_pat_hh;			\
	    PL_hints |= HINT_LOCALIZE_HH;			\
	    bl_pat_hh = NULL;					\
	}							\
	if (bl_pat_stash) {					\
	    PL_curstash = bl_pat_stash;				\
	    CopSTASH_set(&PL_compiling, bl_pat_stash);		\
	    bl_pat_stash = NULL;				\
	}							\
	rx = CALLREGCOMP(pat, flags);				\
	if (bl_pat_src)						\
	    bl_rx_source(aTHX_ rx, bstate->bs_pv.cur);		\
	if (PL_curstash != bl_curstash) {			\
	    PL_curstash = bl_curstash;				\
	    CopSTASH_set(&PL_compiling, bl_copstash);		\
	}							\
	GvHV(PL_hintgv) = bl_hh;				\
	PL_hints = bl_hints;					\
    } STMT_END
#else
# define BL_REGCOMP(pat, flags, rx) rx = CALLREGCOMP(pat, flags)
#endif

/* A REGEXP created at compile-time, as with BEGIN { $re = qr/x/ }: nothing
   of a compiled regexp survives the process, so compile its pattern again
   into the SV, which may be blessed and referenced already. */
#if PERL_VERSION >= 22
/* With code blocks, (?{ }) and (??{ }), it is compiled with their ops, as
   the qr op did it: pregcomp_expr gives the list of the QR op in the anon
   sub of the qr. pregcomp_arg gives an array with a reference to this sub,
   the closure of the qr, and the text for each op of the list, objects of
   overload::constant. Bit 30 of the flags: use re 'eval'. */
EXTCONST regexp_engine PL_core_reg_engine;	/* regcomp.h */
static SV *bl_pat_arg = NULL;
static OP *bl_pat_expr = NULL;
#define BSET_pregcomp_arg(o, arg)	bl_pat_arg = (SV*)(arg)
#define BSET_pregcomp_expr(o, arg)	bl_pat_expr = (OP*)(arg)
#define BSET_pregcomp_sv(sv, arg)					\
    STMT_START {							\
	if (bl_pat_expr && bl_pat_arg && SvTYPE(bl_pat_arg) == SVt_PVAV	\
	    && AvFILLp((AV*)bl_pat_arg) > 0				\
	    && SvROK(AvARRAY((AV*)bl_pat_arg)[0])) {			\
	    AV * const bl_av = (AV*)bl_pat_arg;				\
	    const U32 bl_fl = (U32)(arg) & RXf_PMf_COMPILETIME;		\
	    REGEXP * const bl_rx = PL_core_reg_engine.op_comp(aTHX_	\
		AvARRAY(bl_av) + 1, (int)AvFILLp(bl_av), bl_pat_expr,	\
		&PL_core_reg_engine, NULL,				\
		NULL, bl_fl, bl_fl | PMf_HAS_CV | PMf_IS_QR		\
		| ((arg) & 0x40000000 ? PMf_USE_RE_EVAL : 0));		\
	    bl_pat_expr = NULL;						\
	    bl_pat_arg = NULL;						\
	    SvFLAGS(sv) &= ~((U32)(SVf_THINKFIRST|SVf_OOK));		\
	    sv_setsv(sv, (SV*)bl_rx);					\
	    ReREFCNT_dec(bl_rx);					\
	    ReANY((REGEXP*)(sv))->qr_anoncv				\
		= (CV*)SvREFCNT_inc(SvRV(AvARRAY(bl_av)[0]));		\
	}								\
	else if (bstate->bs_pv.pv) {					\
	    SV * const bl_pat = newSVpvn_flags(bstate->bs_pv.pv,	\
		bstate->bs_pv.cur, SVs_TEMP | ((arg) & 0x80000000 ? SVf_UTF8 : 0)); \
	    REGEXP * bl_rx;						\
	    BL_REGCOMP(bl_pat, (U32)(arg) & 0x3fffffff, bl_rx);		\
	    SvFLAGS(sv) &= ~((U32)(SVf_THINKFIRST|SVf_OOK));		\
	    sv_setsv(sv, (SV*)bl_rx);					\
	    ReREFCNT_dec(bl_rx);					\
	}								\
    } STMT_END
#else
#define BSET_pregcomp_sv(sv, arg) NOOP
#define BSET_pregcomp_arg(o, arg) NOOP
#define BSET_pregcomp_expr(o, arg) NOOP
#endif

#define BSET_gv_sv_assign(sv, arg)	sv_setsv_mg(GvSVn((GV*)sv), arg)

/* A literal pattern compiled with the ops of its code blocks, as
   Perl_pmruntime does it at compile-time. */
#if PERL_VERSION >= 18
EXTCONST regexp_engine PL_core_reg_engine;	/* regcomp.h */
# define BL_PREGCOMP_CODE(o, expr, extra)				\
    STMT_START {							\
	REGEXP * const bl_rx = PL_core_reg_engine.op_comp(aTHX_ NULL, 0, \
	    (expr), &PL_core_reg_engine, NULL, NULL,			\
	    cPMOPx(o)->op_pmflags & RXf_PMf_COMPILETIME,		\
	    cPMOPx(o)->op_pmflags | (extra));				\
	PM_SETRE(cPMOPx(o), bl_rx);					\
    } STMT_END
/* A pattern whose code blocks are those of a qr object: the regex compiler
   parsed the pattern again, in an eval, since its text is not the one
   of the source, changed by a concat overload of its constants. It is
   compiled as the object interpolated, which has the flags of the op:
   pregcomp_arg gives the object, and the list is the op itself: the
   assembler skips an instruction with the argument 0. */
# if PERL_VERSION >= 22
#  define BL_PREGCOMP_QR(o, expr, extra)				\
    STMT_START {							\
	if (bl_pat_arg && SvTYPE(bl_pat_arg) == SVt_REGEXP) {		\
	    SV *bl_pats[2];						\
	    REGEXP *bl_rx;						\
	    bl_pats[0] = sv_2mortal(newSVpvs(""));			\
	    bl_pats[1] = sv_2mortal(newRV_inc(bl_pat_arg));		\
	    bl_pat_arg = NULL;						\
	    bl_rx = PL_core_reg_engine.op_comp(aTHX_ bl_pats, 2, NULL,	\
		&PL_core_reg_engine, NULL, NULL,			\
		cPMOPx(o)->op_pmflags & RXf_PMf_COMPILETIME,		\
		cPMOPx(o)->op_pmflags | (extra));			\
	    PM_SETRE(cPMOPx(o), bl_rx);					\
	}								\
	else								\
	    BL_PREGCOMP_CODE(o, expr, extra);				\
    } STMT_END
# else
#  define BL_PREGCOMP_QR(o, expr, extra) BL_PREGCOMP_CODE(o, expr, extra)
# endif
# define BSET_pregcomp_code(o, arg)	 BL_PREGCOMP_QR(o, arg, 0)
# define BSET_pregcomp_code_eval(o, arg) BL_PREGCOMP_QR(o, arg, PMf_USE_RE_EVAL)
# ifndef ReANY
#  define ReANY(re) ((struct regexp *)SvANY(re))
# endif
# define BSET_re_qr_anoncv(o, arg)					\
    ReANY(PM_GETRE(cPMOPx(o)))->qr_anoncv = (CV*)SvREFCNT_inc(arg)
#else
# define BSET_pregcomp_code(o, arg)	 NOOP
# define BSET_pregcomp_code_eval(o, arg) NOOP
# define BSET_re_qr_anoncv(o, arg)	 NOOP
#endif

/* The refcount of the referent is the saved one, without its weak refs.
   A weak reference may be readonly, as the one to the sub in the pad of
   its closure: sv_rvweaken croaks then. */
#ifndef SVf_PROTECT
# define SVf_PROTECT 0
#endif
#define BSET_rv_weaken(sv)	STMT_START {			\
	if (SvROK(sv) && !SvWEAKREF(sv)) {			\
	    const U32 bl_ro = SvFLAGS(sv) & (SVf_READONLY|SVf_PROTECT); \
	    SvFLAGS(sv) &= ~bl_ro;				\
	    SvREFCNT_inc_simple_void_NN(SvRV(sv));		\
	    sv_rvweaken(sv);					\
	    SvFLAGS(sv) |= bl_ro;				\
	}							\
    } STMT_END

#define BSET_newsv(sv, arg)				\
	    switch(arg) {				\
	    case SVt_PVAV:				\
		sv = (SV*)newAV();			\
		break;					\
	    case SVt_PVHV:				\
		sv = (SV*)newHV();			\
		break;					\
	    default:					\
		sv = newSV(0);				\
		SvUPGRADE(sv, (SVTYPE_t)(arg));           \
	    }                                           \
	    SvREFCNT(sv) = 1
#define BSET_newsvx(sv, arg) STMT_START {		\
	    BSET_newsv(sv, arg & SVTYPEMASK);		\
	    SvFLAGS(sv) = arg;				\
	    BSET_OBJ_STOREX(sv);			\
	} STMT_END

#if (PERL_VERSION > 6)
#define BSET_newop(o, size)	NewOpSz(666, o, size)
#else
#define BSET_newop(o, size)	(o=(OP*)safemalloc(size), memzero(o, size))
#endif
/* arg is encoded as type <<7 and size */
#define BSET_newopx(o, arg) STMT_START {	\
	register int size = arg & 0x7f;		\
	register OP* newop;			\
	BSET_newop(newop, size);		\
	/* newop->op_next = o; XXX */		\
	o = newop;				\
	arg >>= 7;				\
	BSET_op_type(o, arg);			\
	BSET_OBJ_STOREX(o);			\
    } STMT_END

#define BSET_newopn(o, arg) STMT_START {	\
	OP *oldop = o;				\
	BSET_newop(o, arg);			\
	oldop->op_next = o;			\
    } STMT_END

#define BSET_ret(foo) STMT_START {		\
	Safefree(bstate->bs_obj_list);		\
	return 0;				\
    } STMT_END

/* With ithreads a cop and a match-once pattern have the name of their
   stash. CopSTASHPV_set and PmopSTASHPV_set fetch it as bytes, so for a
   package with a unicode name the other stash of these bytes: caller
   returned that one, and use overload in such a package filled its table. */
#if defined(USE_ITHREADS) && PERL_VERSION >= 18
#define BL_STASHPV(pv) \
    ((pv) ? gv_stashpvn(pv, strlen(pv), GV_ADD|bl_name_utf8(pv)) : NULL)
#define BSET_op_pmstashpv(op, arg)	PmopSTASH_set(op, BL_STASHPV(arg))
#else
#define BSET_op_pmstashpv(op, arg)	PmopSTASHPV_set(op, arg)
#endif

/* 
 * stolen from toke.c: better if that was a function.
 * in toke.c there are also #ifdefs for dosish systems and i/o layers
 */

#if defined(HAS_FCNTL) && defined(F_SETFD)
#define set_clonex(fp)				\
	STMT_START {				\
	    int fd = PerlIO_fileno(fp);		\
	    fcntl(fd,F_SETFD,fd >= 3);		\
	} STMT_END
#else
#define set_clonex(fp)
#endif

#ifndef PL_preprocess
#define PL_preprocess 0
#endif

#define BSET_data(dummy,arg)						\
    STMT_START {							\
	GV *gv;								\
	/* P: the package of __DATA__, in the preceding newpv */		\
	const char *pname = (arg == 'P' && bstate->bs_pv.pv)            \
          ? bstate->bs_pv.pv : (arg == 'D')                             \
          ? HvNAME(PL_curstash ? PL_curstash : PL_defstash)             \
          : "main";                                                     \
	const char *gvname = Perl_form(aTHX_ "%s::DATA", pname);	\
	gv = gv_fetchpvn_flags(gvname, strlen(gvname),			\
		GV_ADD|bl_name_utf8(gvname), SVt_PVIO);			\
	GvMULTI_on(gv);							\
	if (!GvIO(gv))							\
	    GvIOp(gv) = newIO();					\
	IoIFP(GvIOp(gv)) = PL_RSFP;					\
	set_clonex(PL_RSFP);						\
	/* Mark this internal pseudo-handle as clean */			\
	IoFLAGS(GvIOp(gv)) |= IOf_UNTAINT;				\
	if ((PERL_VERSION < 11) && PL_preprocess)			\
	    IoTYPE(GvIOp(gv)) = IoTYPE_PIPE;				\
	else if ((PerlIO*)PL_RSFP == PerlIO_stdin())			\
	    IoTYPE(GvIOp(gv)) = IoTYPE_STD;				\
	else								\
	    IoTYPE(GvIOp(gv)) = IoTYPE_RDONLY;				\
	Safefree(bstate->bs_obj_list);					\
	return 1;							\
    } STMT_END

/* stolen from op.c */
#define BSET_load_glob(foo, gv)						\
    STMT_START {							\
        GV *glob_gv;							\
        ENTER;								\
        Perl_load_module(aTHX_ PERL_LOADMOD_NOIMPORT,			\
                newSVpvn("File::Glob", 10), Nullsv, Nullsv, Nullsv);	\
        glob_gv = gv_fetchpv("File::Glob::csh_glob", FALSE, SVt_PVCV);	\
        GvCV_set(gv, GvCV(glob_gv));					\
        SvREFCNT_inc((SV*)GvCV(gv));					\
        GvIMPORTED_CV_on(gv);						\
        LEAVE;								\
    } STMT_END

/*
 * Kludge special-case workaround for OP_MAPSTART
 * which needs the ppaddr for OP_GREPSTART. Blech.
 */
#define BSET_op_type(o, arg) STMT_START {	\
	o->op_type = arg;			\
	if (arg == OP_MAPSTART)			\
	    arg = OP_GREPSTART;			\
	o->op_ppaddr = PL_ppaddr[arg];		\
    } STMT_END
#define BSET_op_ppaddr(o, arg) Perl_croak(aTHX_ "op_ppaddr not yet implemented")
#define BSET_curpad(pad, arg) STMT_START {	\
	PL_comppad = (AV *)arg;			\
	PL_curpad = AvARRAY(arg);		\
    } STMT_END

#ifdef USE_ITHREADS
#define BSET_cop_file(cop, arg)		CopFILE_set(cop,arg)
#if PERL_VERSION == 16
/* 3arg: 6379d4a9 Father Chrysostomos    2012-04-08 20:25:52 */
#define BSET_cop_stashpv(cop, arg)	CopSTASHPV_set(cop,arg,strlen(arg))
#elif PERL_VERSION >= 18
#define BSET_cop_stashpv(cop, arg)	CopSTASH_set(cop, BL_STASHPV(arg))
#else
#define BSET_cop_stashpv(cop, arg)	CopSTASHPV_set(cop,arg)
#endif
/* only warn, not croak, because those are not really important. stash could be. */
#define BSET_cop_filegv(cop, arg)	Perl_warn(aTHX_ "cop_filegv with ITHREADS not yet implemented")
#define BSET_cop_stash(cop,arg)		Perl_warn(aTHX_ "cop_stash with ITHREADS not yet implemented")
#else
/* this works now that Sarathy's changed the CopFILE_set macro to do the SvREFCNT_inc()
	-- BKS 6-2-2000 */
/* that really meant the actual CopFILEGV_set */
#define BSET_cop_filegv(cop, arg)	CopFILEGV_set(cop,arg)
#define BSET_cop_stash(cop,arg)		CopSTASH_set(cop,(HV*)arg)
#define BSET_cop_file(cop, arg)		Perl_warn(aTHX_ "cop_file without ITHREADS not yet implemented")
#define BSET_cop_stashpv(cop, arg)	Perl_warn(aTHX_ "cop_stashpv without ITHREADS not yet implemented")
#endif
#if PERL_VERSION < 11
# define BSET_cop_label(cop, arg)	(cop)->cop_label = arg
#else
/* See op.c:Perl_newSTATEOP. Test 21 */
# if (PERL_VERSION < 13) || ((PERL_VERSION == 13) && (PERL_SUBVERSION < 5))
#  if defined(_WIN32) || defined(AIX)
#   define BSET_cop_label(cop, arg)      /* Unlucky. Not exported with 5.12 and 5.14 */
    /* XXX Check in Makefile.PL if patched. cygwin has -Wl=export-all-symbols */
#   error "cop_label is not part of the public API for your perl. Try a perl <5.12 or >5.15"
#  else
#   define BSET_cop_label(cop, arg)	(cop)->cop_hints_hash = \
        Perl_store_cop_label(aTHX_ (cop)->cop_hints_hash, arg)
#  endif
# else /* officially added with 5.15.1 aebc0cbee */
#  if  (PERL_VERSION > 15) || ((PERL_VERSION == 15) && (PERL_SUBVERSION > 0))
/* utf8 labels #318: a label without the utf8 pragma is ascii only */
#   define BSET_cop_label(cop, arg)	Perl_cop_store_label(aTHX_ (cop), arg, strlen(arg), \
        (!is_ascii_string((U8*)arg, strlen(arg)) \
         && is_utf8_string((U8*)arg, strlen(arg))) ? SVf_UTF8 : 0)
#  else
/* changed (macro -> function) with 5.13.4-5 a77ac40c5b8. Windows still out of luck.
   XXX Check in Makefile.PL if patched. cygwin has -Wl=export-all-symbols */
#   if defined(_WIN32) || defined(AIX)
#    define BSET_cop_label(cop, arg)
#    error "cop_label is not part of the public API for your perl. Try a perl <5.12 or >5.15"
#   else
#    define BSET_cop_label(cop, arg)	Perl_store_cop_label(aTHX_ (cop), arg, strlen(arg), 0)
#   endif
#  endif
# endif
#endif

/* This is stolen from the code in newATTRSUB() */
#if PERL_VERSION < 10
#define PL_HINTS_PRIVATE (PL_hints & HINT_PRIVATE_MASK)
#else
/* Hints are now stored in a dedicated U32, so the bottom 8 bits are no longer
   special and there is no need for HINT_PRIVATE_MASK for COPs. */
#define PL_HINTS_PRIVATE (PL_hints)
#endif

#if (PERL_VERSION > 16)
/* A BEGIN block which is run again sees $^H and %^H of its compile-time,
   from its first cop: no overloading '""'; use overloading '""'; looks
   into $^H{overloading}. They were the ones of the use ByteLoader line. */
/* Returns true if the hints were set, with the old ones to restore */
static bool
bl_begin_hints(pTHX_ CV *cv, U32 *old_hints, HV **old_hh)
{
# ifdef cophh_2hv
    OP *o;
    if (SvTYPE((SV*)cv) != SVt_PVCV || CvISXSUB(cv))
        return FALSE;
    for (o = CvSTART(cv); o; o = o->op_next) {
        if (o->op_type == OP_NEXTSTATE || o->op_type == OP_DBSTATE) {
            const COP * const cop = (const COP*)o;
            HV *hv = NULL;
            *old_hints = PL_hints;
            *old_hh = GvHV(PL_hintgv);
            PL_hints = cop->cop_hints & ~HINT_LOCALIZE_HH;
            if (CopHINTHASH_get(cop)) {
                /* a copy with writable values, as %^H at compile-time */
                HV * const chain = cophh_2hv(CopHINTHASH_get(cop), 0);
                hv = hv_copy_hints_hv(chain);
                SvREFCNT_dec(chain);
                PL_hints |= HINT_LOCALIZE_HH;
            }
            else {
                /* never without: ${^OPEN} = ... of open.pm stores into it,
                   and crashed in the mg_set of the lost value */
                hv = newHV();
                hv_magic(hv, NULL, PERL_MAGIC_hints);
            }
            GvHV(PL_hintgv) = hv;
            return TRUE;
        }
    }
# else
    PERL_UNUSED_ARG(cv);
    PERL_UNUSED_ARG(old_hints);
    PERL_UNUSED_ARG(old_hh);
# endif
    return FALSE;
}
static void
bl_begin_hints_restore(pTHX_ U32 old_hints, HV *old_hh)
{
    HV * const hv = GvHV(PL_hintgv);
    GvHV(PL_hintgv) = old_hh;
    PL_hints = old_hints;
    SvREFCNT_dec(hv);
}
#define BSET_push_begin(ary,cv)				\
	STMT_START {					\
            I32 oldscope = PL_scopestack_ix;		\
            U32 bl_old_hints = 0;			\
            HV *bl_old_hh = NULL;			\
            bool bl_hints_set;				\
            ENTER;					\
            SAVECOPFILE(&PL_compiling);			\
            SAVECOPLINE(&PL_compiling);			\
            if (!PL_beginav)				\
                PL_beginav = newAV();			\
            av_push(PL_beginav, (SV*)cv);		\
            SvANY((CV*)cv)->xcv_gv_u.xcv_gv = 0; /* cv has been hijacked */\
            bl_hints_set = bl_begin_hints(aTHX_ (CV*)cv, &bl_old_hints, &bl_old_hh); \
            call_list(oldscope, PL_beginav);		\
            if (bl_hints_set)				\
                bl_begin_hints_restore(aTHX_ bl_old_hints, bl_old_hh); \
            PL_curcop = &PL_compiling;			\
            CopHINTS_set(&PL_compiling, (U8)PL_HINTS_PRIVATE);	\
            LEAVE;					\
	} STMT_END
#else
#if (PERL_VERSION >= 10)
#define BSET_push_begin(ary,cv)				\
	STMT_START {					\
            I32 oldscope = PL_scopestack_ix;		\
            ENTER;					\
            SAVECOPFILE(&PL_compiling);			\
            SAVECOPLINE(&PL_compiling);			\
            if (!PL_beginav)				\
                PL_beginav = newAV();			\
            av_push(PL_beginav, (SV*)cv);		\
            SvANY((CV*)cv)->xcv_gv = 0; /* cv has been hijacked */\
            call_list(oldscope, PL_beginav);		\
            PL_curcop = &PL_compiling;			\
            CopHINTS_set(&PL_compiling, (U8)PL_HINTS_PRIVATE);	\
            LEAVE;					\
	} STMT_END
#else
#if (PERL_VERSION >= 8)
#define BSET_push_begin(ary,cv)				\
	STMT_START {					\
            I32 oldscope = PL_scopestack_ix;		\
            ENTER;					\
            SAVECOPFILE(&PL_compiling);			\
            SAVECOPLINE(&PL_compiling);			\
            if (!PL_beginav)				\
                PL_beginav = newAV();			\
            av_push(PL_beginav, (SV*)cv);		\
	    GvCV(CvGV(cv)) = 0;               /* cv has been hijacked */\
            call_list(oldscope, PL_beginav);		\
            PL_curcop = &PL_compiling;			\
            PL_compiling.op_private = (U8)(PL_hints & HINT_PRIVATE_MASK);\
            LEAVE;					\
	} STMT_END
#else
/* this is simply stolen from the code in newATTRSUB() */
#define BSET_push_begin(ary,cv)				\
	STMT_START {					\
	    I32 oldscope = PL_scopestack_ix;		\
	    ENTER;					\
	    SAVECOPFILE(&PL_compiling);			\
	    SAVECOPLINE(&PL_compiling);			\
	    save_svref(&PL_rs);				\
	    sv_setsv(PL_rs, PL_nrs);			\
	    if (!PL_beginav)				\
		PL_beginav = newAV();			\
	    av_push(PL_beginav, cv);			\
	    call_list(oldscope, PL_beginav);		\
	    PL_curcop = &PL_compiling;			\
	    PL_compiling.op_private = PL_hints;		\
	    LEAVE;					\
	} STMT_END
#endif
#endif
#endif

#define BSET_push_init(ary,cv)				\
	STMT_START {					\
	    av_unshift((PL_initav ? PL_initav : 	\
		(PL_initav = newAV(), PL_initav)), 1); 	\
	    av_store(PL_initav, 0, cv);			\
	} STMT_END
#define BSET_push_end(ary,cv)				\
	STMT_START {					\
	    av_unshift((PL_endav ? PL_endav : 		\
	    (PL_endav = newAV(), PL_endav)), 1);	\
	    av_store(PL_endav, 0, cv);			\
	} STMT_END
#define BSET_OBJ_STORE(obj, ix)				\
	((I32)ix > bstate->bs_obj_list_fill ?		\
	 bset_obj_store(aTHX_ bstate, obj, (I32)ix) : 	\
	 (bstate->bs_obj_list[ix] = obj),		\
	 bstate->bs_ix = ix+1)
#define BSET_OBJ_STOREX(obj)                                \
        (bstate->bs_ix > bstate->bs_obj_list_fill ?         \
	 bset_obj_store(aTHX_ bstate, obj, bstate->bs_ix) : \
	 (bstate->bs_obj_list[bstate->bs_ix] = obj),	    \
	 bstate->bs_ix++)

#define BSET_signal(cv, name)						\
	mg_set(*hv_store(GvHV(gv_fetchpv("SIG", GV_ADD, SVt_PVHV)),	\
		name, strlen(name), cv, 0))
/* 5.008? */
#ifndef hv_name_set
#define hv_name_set(hv,name,length,flags) \
    (HvNAME((hv)) = (name) ? savepvn(name, length) : 0)
#endif
#define BSET_xhv_name(hv, name)	hv_name_set((HV*)hv, name, strlen(name), bl_name_utf8(name))
#define BSET_cop_arybase(c, b) CopARYBASE_set(c, b)
#if PERL_VERSION < 10
#define BSET_cop_warnings(c, sv) c->cop_warnings = sv;
#else
/* v5.37.6-80-gf8552c1a7e: char *cop_warnings, a refcounted pv */
# if PERL_VERSION > 37 || (PERL_VERSION == 37 && PERL_SUBVERSION >= 6)
#  define WARNINGS_T char *
# else
#  define WARNINGS_T STRLEN *
# endif
# if PERL_VERSION > 43 || (PERL_VERSION == 43 && PERL_SUBVERSION >= 2)
/* proto.h declares Perl_new_warnings_bitfield only for PERL_CORE || PERL_EXT */
PERL_CALLCONV char *Perl_new_warnings_bitfield(pTHX_ char *buffer, const char * const bits, STRLEN size);
# endif
#define BSET_cop_warnings(c, w) \
	STMT_START {							\
	    if (specialWARN((WARNINGS_T)w)) {				\
		c->cop_warnings = (WARNINGS_T)w;			\
	    } else {							\
		STRLEN len;						\
		const char *const p = SvPV_const(w, len);		\
		c->cop_warnings =					\
		    Perl_new_warnings_bitfield(aTHX_ NULL, p, len);	\
		SvREFCNT_dec(w);					\
	    }								\
	} STMT_END
#endif

#if PERL_VERSION < 10
#define BSET_gp_sv(gv, arg)		GvSV((GV*)gv) = arg
#elif PERL_VERSION >= 21 /* v5.21.7-259-g819b139 2015-01-04 */
#define BSET_gp_sv(gv, arg)		\
    isGV_with_GP_on((GV*)gv);		\
    GvSV((GV*)gv) = arg
#else
#define BSET_gp_sv(gv, arg)		\
    isGV_with_GP_on((GV*)gv);		\
    GvSVn((GV*)gv) = arg
#endif

#if PERL_VERSION < 10
# define BSET_gp_file(gv, file)	GvFILE((GV*)gv) = file
#else
/* unshare_hek not public */
# if defined(WIN32)
#  define BSET_gp_file(gv, file)                                \
	STMT_START {						\
	    STRLEN len = strlen(file);				\
	    U32 hash;						\
	    PERL_HASH(hash, file, len);				\
	    GvFILE_HEK(gv) = share_hek(file, len, hash);	\
	    Safefree(file);					\
	} STMT_END
# else
#  define BSET_gp_file(gv, file)                                \
	STMT_START {						\
	    STRLEN len = strlen(file);				\
	    U32 hash;						\
	    PERL_HASH(hash, file, len);				\
	    if(GvFILE_HEK(gv)) {				\
		Perl_unshare_hek(aTHX_ GvFILE_HEK(gv));		\
	    }							\
	    GvFILE_HEK(gv) = share_hek(file, len, hash);	\
	    Safefree(file);					\
	} STMT_END
# endif
#endif

/* old reading new + new reading old */
#define BSET_op_pmflags(r, arg)		r = arg

/* A glob copy in a scalar, my $g = *foo or use constant bar => *foo: a new
   SV which shares the GP of the glob, as the assignment of it. Fetched by
   its name it was the glob of the stash itself, with SVf_FAKE: an
   assignment to the scalar removed the glob of the program. */
#define BSET_gv_copyx(sv, arg)						\
    STMT_START {							\
	sv = newSV(0);							\
	sv_setsv_flags(sv, (SV*)(arg), 0);				\
	/* the count of the GP is the saved one, with the copy */	\
	if (isGV_with_GP(sv) && GvGP((GV*)sv) && GvREFCNT(sv) > 1)	\
	    GvREFCNT(sv)--;						\
	BSET_OBJ_STOREX(sv);						\
    } STMT_END
/* The copy of a glob which got another GP since, as with undef *foo: a new
   glob with the name of the preceding newpv in the stash arg, not an entry
   of it, with a GP of its own. */
#if PERL_VERSION >= 16
#define BSET_gv_newx(sv, arg)						\
    STMT_START {							\
	sv = newSV(0);							\
	gv_init_pvn((GV*)sv, (HV*)(arg), bstate->bs_pv.pv, bstate->bs_pv.cur, \
		    GV_ADDMULTI | bl_name_utf8n(bstate->bs_pv.pv, bstate->bs_pv.cur)); \
	BSET_OBJ_STOREX(sv);						\
    } STMT_END
#endif

/* sub utf8::valid :lvalue :method; The attributes of a declaration for an
   XSUB, which is not saved. Not yet there if its module is loaded later. */
#define BSET_gp_cv_attrs(sv, arg)					\
    STMT_START {							\
	if (sv && isGV_with_GP(sv) && GvCV((GV*)sv))			\
	    CvFLAGS(GvCV((GV*)sv)) |= (arg);				\
    } STMT_END

/* cperl: the call checker of a macro, which runs it, is a C function. Its
   magic is not saved, macro_install sets it again. */
#ifdef CVf_MACRO
#define BSET_xcv_macro(sv)						\
    Perl_macro_install(aTHX_ (CV*)sv,					\
		       newPADNAMEpvn(bstate->bs_pv.pv, bstate->bs_pv.cur))
#else
#define BSET_xcv_macro(sv)	NOOP
#endif

/* cperl: the pristine optree of an inlinable sub. cv_undef disables the
   guards of its inlined calls only with it. */
#ifdef CVf_INLINABLE
#define BSET_xcv_inline(cv, arg)	(CvINLINE((CV*)(cv)) = (OP*)(arg))
#else
#define BSET_xcv_inline(cv, arg)	NOOP
#endif

/* cperl: the type of the value of an op, with its origin */
#ifdef OpRETTYPE
#define BSET_op_rettype(o, arg)		((o)->op_rettype = (U8)(arg))
#else
#define BSET_op_rettype(o, arg)		NOOP
#endif

/* A boolean of 5.36 has the string of PL_sv_yes or PL_sv_no: a copy of
   them. The flags are set after it. */
#ifdef SvIsBOOL
#define BSET_sv_bool(sv, arg)						\
    STMT_START {							\
	SvFLAGS(sv) &= SVTYPEMASK;					\
	sv_setsv(sv, (arg) == 1 ? &PL_sv_yes : &PL_sv_no);		\
    } STMT_END
#else
#define BSET_sv_bool(sv, arg)		NOOP
#endif

/* A saved @ISA: only its change enters the class into PL_isarev of its
   parents, by its set magic. Without, a method redefined at run-time in a
   parent was not seen by a class which had it cached. */
#define BSET_isa_changed(sv)						\
    STMT_START {							\
	if (sv && SvTYPE(sv) == SVt_PVAV && SvSMAGICAL(sv))		\
	    mg_set(sv);							\
    } STMT_END

/* An in-memory handle to read from, opened in a BEGIN block: opened again
   on the reference to the rest of its text. */
#ifdef WIN32
/* The perl dll does not export PerlIO_openn: as PerlIOScalar_open does it */
#include "perliol.h"
#define BSET_xio_scalar(sv, arg) STMT_START {				\
	PerlIO_funcs *bl_tab = PerlIO_find_layer(aTHX_ "scalar", 6, 1);	\
	PerlIO *bl_f = bl_tab						\
	    ? PerlIO_push(aTHX_ PerlIO_allocate(aTHX), bl_tab, "r", (SV*)(arg)) \
	    : NULL;							\
	if (bl_f)							\
	    PerlIOBase(bl_f)->flags |= PERLIO_F_OPEN;			\
	IoIFP(sv) = bl_f;						\
    } STMT_END
#else
#define BSET_xio_scalar(sv, arg) STMT_START {				\
	SV *bl_text = (SV*)(arg);					\
	IoIFP(sv) = PerlIO_openn(aTHX_ NULL, "r", -1, 0, 0, NULL, 1, &bl_text); \
    } STMT_END
#endif
/* restore dups for stdin, stdout and stderr */
#define BSET_xio_ifp(sv,fd) STMT_START {            \
    if (fd == 0) {				    \
      IoIFP(sv) = IoOFP(sv) = PerlIO_stdin();	    \
    } else if (fd == 1) {                           \
      IoIFP(sv) = IoOFP(sv) = PerlIO_stdout();      \
    } else if (fd == 2) {                           \
      IoIFP(sv) = IoOFP(sv) = PerlIO_stderr();      \
    }                                               \
  } STMT_END

#if PERL_VERSION >= 22
/* The names and pads are set by padl_name and padl_sym. Not pad_new(),
   which would also switch PL_comppad and friends of the main program
   being compiled. */
#define BSET_newpadlx(padl, arg)  STMT_START {      \
    PAD **ary;                                      \
    PERL_UNUSED_VAR(arg);                           \
    Newxz(padl, 1, PADLIST);                        \
    Newxz(ary, 2, PAD *);                           \
    PadlistMAX(padl) = 1;                           \
    PadlistARRAY(padl) = ary;                       \
    BSET_OBJ_STOREX(padl);                          \
  } STMT_END
#elif PERL_VERSION >= 17
#define BSET_newpadlx(padl, arg)  STMT_START {      \
    padl = pad_new(arg);                            \
    BSET_OBJ_STOREX(padl);                          \
  } STMT_END
#endif
#if PERL_VERSION >= 17
#if PERL_VERSION >= 22
/* no binary names of lexvars. The flags are set by padn_flags.
   "" is the name of the constants, &PL_padname_const */
#define BSET_newpadnx(pn, pv) STMT_START {    \
    if (*(pv)) {                              \
        pn = newPADNAMEpvn(pv, strlen(pv));   \
        PadnameFLAGS(pn) = 0;                 \
    } else                                    \
        pn = &PL_padname_const;               \
    BSET_OBJ_STOREX(pn);                      \
  } STMT_END
/* cperl: the nameless [0] with the return type of an extern sub */
#define BSET_newpadn_empty(pn) STMT_START {   \
    pn = newPADNAMEpvn("", 0);                \
    PadnameFLAGS(pn) = 0;                     \
    BSET_OBJ_STOREX(pn);                      \
  } STMT_END
/* The name was already set by newpadnx */
#define BSET_padn_pv(pn, pv)    PERL_UNUSED_VAR(pv)
#define BSET_newpadnlx(padnl, max)  STMT_START {        \
    padnl = newPADNAMELIST(max);                        \
    BSET_OBJ_STOREX(padnl);                             \
  } STMT_END
/* Beware: PadnamelistMAX == xpadnl_fill (-1).
   A NULL name (index 0) is the name of the temporaries. */
#define BSET_padnl_push(sv, pn)  STMT_START {           \
    PADNAMELIST* padnl = (PADNAMELIST*)sv;              \
    SSize_t ix = 1+PadnamelistMAX((PADNAMELIST*)padnl); \
    padnamelist_store(padnl, ix,                        \
        pn ? (PADNAME*)pn : &PL_padname_undef);         \
  } STMT_END
#define BSET_unop_aux(op, pv)  STMT_START {           \
    cUNOP_AUXx(op)->op_aux = ((UNOP_AUX_item *)pv)+1; \
  } STMT_END
/* cperl #438: the op_aux array item by item. arg is the number of
   items, with bit 31 set with the hidden length slot op_aux[-1]. */
#define BSET_unop_aux_new(op, arg)  STMT_START {                \
    const U32 n = (arg) & 0x7fffffff;                           \
    UNOP_AUX_item *aux;                                         \
    if ((arg) & 0x80000000) {                                   \
        aux = (UNOP_AUX_item*)PerlMemShared_malloc(             \
                  sizeof(UNOP_AUX_item) * (n + 1));             \
        aux->uv = n;                                            \
        aux++;                                                  \
    } else {                                                    \
        aux = (UNOP_AUX_item*)PerlMemShared_malloc(             \
                  sizeof(UNOP_AUX_item) * (n ? n : 1));         \
    }                                                           \
    cUNOP_AUXx(op)->op_aux = bstate->bs_aux = aux;              \
  } STMT_END
#define BSET_unop_aux_iv(op, arg)  ((bstate->bs_aux++)->iv = (arg))
#define BSET_unop_aux_sv(op, arg)  ((bstate->bs_aux++)->sv = (arg))
#ifdef PERL_MULTICONCAT_HEADER_SIZE
/* the multiconcat strings, 0: the preceding newpv, else the same
   string as op_aux[arg] */
#define BSET_unop_aux_pv(op, arg)  STMT_START {                 \
    if (arg)                                                    \
        bstate->bs_aux->pv = cUNOP_AUXx(op)->op_aux[arg].pv;    \
    else {                                                      \
        bstate->bs_aux->pv = savesharedpvn(bstate->bs_pv.pv,    \
                                           bstate->bs_pv.cur);  \
        Safefree(bstate->bs_pv.pv);                             \
        bstate->bs_pv.pv = NULL;                                \
    }                                                           \
    bstate->bs_aux++;                                           \
  } STMT_END
#else
#define BSET_unop_aux_pv(op, arg)                               \
    Perl_croak(aTHX_ "unop_aux_pv not supported in this perl")
#endif
#if PERL_VERSION >= 44
/* 5.44 signatures: the items min_args, n_positional, n_named, slurpy,
   slurpy_padix, n_positional param_padix and the named padix, namepv,
   is_required to the struct op_multiparam_aux, see aux_items in C.xs */
#define BSET_unop_aux_multiparam(op)  STMT_START {                     \
    UNOP_AUX_item *items = cUNOP_AUXx(op)->op_aux;                      \
    const size_t n_pos = items[1].uv;                                   \
    const size_t n_named = items[2].uv;                                 \
    size_t j;                                                           \
    struct op_multiparam_aux *p = (struct op_multiparam_aux *)         \
        PerlMemShared_malloc(sizeof(struct op_multiparam_aux)           \
                             + n_pos * sizeof(PADOFFSET));              \
    p->min_args = items[0].uv;                                          \
    p->n_positional = n_pos;                                            \
    p->n_named = n_named;                                               \
    p->slurpy = (char)items[3].iv;                                      \
    p->slurpy_padix = (PADOFFSET)items[4].uv;                           \
    p->param_padix = (PADOFFSET *)((char *)p                            \
                                   + sizeof(struct op_multiparam_aux)); \
    for (j = 0; j < n_pos; j++)                                         \
        p->param_padix[j] = (PADOFFSET)items[5 + j].uv;                 \
    p->named = n_named                                                  \
        ? (struct op_multiparam_named_aux *)PerlMemShared_malloc(       \
              n_named * sizeof(struct op_multiparam_named_aux))         \
        : NULL;                                                         \
    for (j = 0; j < n_named; j++) {                                     \
        struct op_multiparam_named_aux *named = p->named + j;          \
        UNOP_AUX_item *it = items + 5 + n_pos + 3 * j;                  \
        named->padix = (PADOFFSET)it[0].uv;                             \
        named->namepv = it[1].pv;                                       \
        named->namelen = strlen(it[1].pv);                              \
        PERL_HASH(named->namehash, named->namepv, named->namelen);      \
        named->is_required = cBOOL(it[2].iv);                           \
    }                                                                   \
    PerlMemShared_free(items);                                          \
    cUNOP_AUXx(op)->op_aux = (UNOP_AUX_item *)p;                        \
  } STMT_END
#else
#define BSET_unop_aux_multiparam(op)                                    \
    Perl_croak(aTHX_ "unop_aux_multiparam not supported in this perl")
#endif
/* The root of a sub with a body. The stub of a sub defined after a BEGIN
   block which is run again may be the XSUB of a module of this block by
   now, as for sub ceil in package POSIX after BEGIN { require POSIX }:
   newXS takes the stub. Its body replaces the XSUB, so it is none anymore.
   The flags of a plain sub, 0, are not stored: it was called as XSUB, and
   CvPADLIST asserts that it is none. */
#ifdef CvISXSUB_off
#define BSET_xcv_root(cv, arg) STMT_START {	\
	CvISXSUB_off((CV*)(cv));		\
	CvROOT((CV*)(cv)) = arg;		\
    } STMT_END
#else
#define BSET_xcv_root(cv, arg)	(CvROOT((CV*)(cv)) = arg)
#endif
/* the features of a COP: a U32 until 5.36, then a struct cop_feature_t of
   COP_FEATURE_SIZE U32s, which is 1 so far */
#ifdef COP_FEATURE_SIZE
#define BcCOP_features(o)  ((o)->cop_features.bits[0])
#elif defined(SAVEFEATUREBITS)
#define BcCOP_features(o)  ((o)->cop_features)
#else
/* no cop_features before 5.31.x, B::COP::features in C.xs neither */
static U32 bc_no_cop_features;
#define BcCOP_features(o)  bc_no_cop_features
#endif
/* argelem: the op_aux pointer is the pad offset */
#define BSET_unop_aux_ptr(op, arg)                              \
    (cUNOP_AUXx(op)->op_aux = INT2PTR(UNOP_AUX_item*, (arg)))
/* cperl classes */
#ifdef HvFIELDS_get
#define BSET_hv_auxinit(hv)                                     \
    if (!SvOOK(hv)) { hv_iterinit((HV*)hv); SvOOK_on(hv); }
#define BSET_xhv_aux_flags(hv, arg)  STMT_START {               \
    BSET_hv_auxinit(hv);                                        \
    HvAUX((HV*)hv)->xhv_aux_flags |= (arg);                     \
  } STMT_END
/* the field buffer, from newpv */
#define BSET_xhv_fields(hv)  STMT_START {                       \
    char * const buf = (char*)PerlMemShared_malloc(bstate->bs_pv.cur); \
    Copy(bstate->bs_pv.pv, buf, bstate->bs_pv.cur, char);       \
    BSET_hv_auxinit(hv);                                        \
    HvFIELDS((HV*)hv) = buf;                                    \
    Safefree(bstate->bs_pv.pv);                                 \
    bstate->bs_pv.pv = NULL;                                    \
  } STMT_END
#ifdef HvFIELDINFO
#define BSET_xhv_fieldinfo_new(hv, arg)  STMT_START {           \
    BSET_hv_auxinit(hv);                                        \
    Newxz(HvAUX((HV*)hv)->xhv_aux_fieldinfo, (arg)+1, struct class_field); \
  } STMT_END
/* append the padname of the next field */
#define BSET_xhv_fieldinfo_pn(hv, arg)  STMT_START {            \
    struct class_field *f = HvAUX((HV*)hv)->xhv_aux_fieldinfo;  \
    while (f->pn) f++;                                          \
    f->pn = (PADNAME*)(arg);                                    \
  } STMT_END
/* the default value of the last field */
#define BSET_xhv_fieldinfo_sv(hv, arg)  STMT_START {            \
    struct class_field *f = HvAUX((HV*)hv)->xhv_aux_fieldinfo;  \
    while (f[1].pn) f++;                                        \
    f->sv = (arg);                                              \
  } STMT_END
#else
/* cperl before 5.32: no class field infos */
#define BSET_xhv_fieldinfo_new(hv, arg)                         \
    Perl_croak(aTHX_ "No class field infos in this perl")
#define BSET_xhv_fieldinfo_pn(hv, arg)  BSET_xhv_fieldinfo_new(hv, 0)
#define BSET_xhv_fieldinfo_sv(hv, arg)  BSET_xhv_fieldinfo_new(hv, 0)
#endif
#else
#define BSET_xhv_aux_flags(hv, arg)                             \
    Perl_croak(aTHX_ "No classes in this perl")
#define BSET_xhv_fields(hv)          BSET_xhv_aux_flags(hv, 0)
#define BSET_xhv_fieldinfo_new(hv, arg) BSET_xhv_aux_flags(hv, 0)
#define BSET_xhv_fieldinfo_pn(hv, arg)  BSET_xhv_aux_flags(hv, 0)
#define BSET_xhv_fieldinfo_sv(hv, arg)  BSET_xhv_aux_flags(hv, 0)
#endif
#else
#define BSET_newpadnlx(padnl, flags)  STMT_START {      \
    padnl = (AV*)pad_new(flags);                        \
    BSET_OBJ_STOREX(padnl);                             \
  } STMT_END
#endif
/* PadlistNAMES broken as lvalue with v5.21.6-197-g0f94cb1,
   fixed with 5.22.1 and 5.23.0 */
#if (PERL_VERSION == 22) || ( PERL_VERSION == 21 && PERL_SUBVERSION > 5)
# undef PadlistNAMES
# define PadlistNAMES(pl)       *((PADNAMELIST **)PadlistARRAY(pl))
#endif
#define BSET_padl_name(padl, pad)  PadlistARRAY((PADLIST*)padl)[0] = (PAD*)pad
#define BSET_padl_sym(padl, pad)   PadlistARRAY((PADLIST*)padl)[1] = (PAD*)pad
#define BSET_xcv_name_hek(cv, arg)                                      \
  STMT_START {                                                          \
    U32 hash; I32 len = strlen(arg);                                    \
    PERL_HASH(hash, arg, len);                                          \
    /* a unicode name as utf8 hek: Undefined subroutine &name with the  \
       bytes of the name of my sub */                                   \
    ((XPVCV*)MUTABLE_PTR(SvANY(cv)))->xcv_gv_u.xcv_hek =                \
        share_hek(arg, bl_name_utf8(arg) ? -len : len, hash);           \
    CvNAMED_on(cv);                                                     \
  } STMT_END
#endif

/* The perl5 class feature, since 5.37.9 */
#ifdef HvSTASH_IS_CLASS
#ifdef WIN32
/* The perl dll does not export injected_constructor of class.c: it is the
   XSUB of the constructor of any class. */
PERL_STATIC_INLINE XSUBADDR_t
bl_injected_constructor(pTHX)
{
    CV *cv = get_cv("ByteLoader::_class::new", 0);
    if (!cv) {
        eval_pv("use feature 'class'; no warnings; class ByteLoader::_class { }", TRUE);
        cv = get_cv("ByteLoader::_class::new", 0);
    }
    return CvXSUB(cv);
}
#define BL_injected_constructor bl_injected_constructor(aTHX)
#else
XS_EXTERNAL(injected_constructor); /* class.c */
#define BL_injected_constructor injected_constructor
#endif
/* As class_setup_stash, without the compiler state. The pointers of the
   class and the fields are not counted, their refcounts are stored with
   these. */
#define BSET_xhv_class_new(hv, arg)  STMT_START {                       \
    HV * const stash = (HV*)(hv);                                       \
    if (!HvSTASH_IS_CLASS(stash)) {                                     \
        struct xpvhv_aux * const aux = HvAUX(stash);                    \
        SV * const name = Perl_newSVpvf(aTHX_ "%" HEKf "::new",         \
                                        HEKfARG(HvNAME_HEK(stash)));    \
        CV * const cv = newXS_flags(SvPV_nolen(name), BL_injected_constructor, \
                                    "class.c", NULL, SvUTF8(name));     \
        SvREFCNT_dec_NN(name);                                          \
        BSET_class_new_stash(cv, stash);                                \
        aux->xhv_class_superclass    = NULL;                            \
        aux->xhv_class_initfields_cv = NULL;                            \
        aux->xhv_class_adjust_blocks = NULL;                            \
        aux->xhv_class_fields        = NULL;                            \
        aux->xhv_class_next_fieldix  = (arg) & 0x7fffffff;              \
        aux->xhv_class_param_map     = NULL;                            \
        aux->xhv_class_suspended_initfields_compcv = NULL;              \
        BSET_class_sealed(aux, arg);                                    \
        aux->xhv_aux_flags |= HvAUXf_IS_CLASS;                          \
    }                                                                   \
  } STMT_END
#if PERL_VERSION > 41 || (PERL_VERSION == 41 && PERL_SUBVERSION >= 1)
#define BSET_class_new_stash(cv, stash)  CvSTASH_set(cv, stash)
#else
#define BSET_class_new_stash(cv, stash)                                 \
    CvXSUBANY(cv).any_sv = (SV*)stash; CvREFCOUNTED_ANYSV_on(cv)
#endif
#ifdef HvCLASSf_SEALED
#define BSET_class_sealed(aux, arg)                                     \
    aux->xhv_class_flags = ((arg) & 0x80000000) ? HvCLASSf_SEALED : 0;  \
    aux->xhv_class_subclasses_pending_seal = NULL
#else
#define BSET_class_sealed(aux, arg)  NOOP
#endif
#define BSET_xhv_class_sv(hv, arg)  STMT_START {                        \
    struct xpvhv_aux * const aux = HvAUX((HV*)(hv));                    \
    switch (SvTYPE(arg)) {                                              \
    case SVt_PVCV: aux->xhv_class_initfields_cv = (CV*)(arg); break;    \
    case SVt_PVAV: aux->xhv_class_adjust_blocks = (AV*)(arg); break;    \
    default:                                                            \
        if (HvNAME_get((HV*)(arg)))                                     \
            aux->xhv_class_superclass = (HV*)(arg);                     \
        else                                                            \
            aux->xhv_class_param_map = (HV*)(arg);                      \
    }                                                                   \
  } STMT_END
#define BSET_xhv_class_fields(hv, arg)                                  \
    HvAUX((HV*)(hv))->xhv_class_fields = (PADNAMELIST*)(arg)
/* Not shared with the outer names of the methods: each has its own
   fieldinfo, the outer ones count their fieldstash and paramname. */
#define BSET_padn_fieldinfo(pn, arg)  STMT_START {                      \
    struct padname_fieldinfo *info;                                     \
    Newxz(info, 1, struct padname_fieldinfo);                           \
    info->refcount = 1;                                                 \
    info->fieldix = (arg) & 0x3fffffff;                                 \
    if ((arg) & 0x40000000) info->def_if_undef = -1;                  \
    if ((arg) & 0x80000000) info->def_if_false = -1;                  \
    PadnameFIELDINFO(pn) = info;                                        \
  } STMT_END
#define BSET_padn_field_sv(pn, arg)  STMT_START {                       \
    struct padname_fieldinfo * const info = PadnameFIELDINFO(pn);       \
    if (PadnameOUTER(pn))                                               \
        SvREFCNT_inc_simple_void_NN(arg);                               \
    if (SvTYPE(arg) == SVt_PVHV)                                        \
        info->fieldstash = (HV*)(arg);                                  \
    else                                                                \
        info->paramname = (arg);                                        \
  } STMT_END
/* sv_clear frees the fields array */
#define BSET_xobj_new(sv, arg)  STMT_START {                            \
    Newxz(ObjectFIELDS(sv), arg, SV*);                                  \
    ObjectMAXFIELD(sv) = -1;                                            \
  } STMT_END
#define BSET_xobj_field(sv, arg)                                        \
    ObjectFIELDS(sv)[++ObjectMAXFIELD(sv)] = (arg)
#endif

#ifndef _OP_SIBPARENT_FIELDNAME
#  define _OP_SIBPARENT_FIELDNAME op_sibling
#endif
#ifndef OpSIBLING
#  define OpSIBLING(o)        (o)->_OP_SIBPARENT_FIELDNAME
#  define OpSIBLING_set(o, v) (o)->_OP_SIBPARENT_FIELDNAME = (v)
#  define OpMAYBESIB_set(o, s, p) OpSIBLING_set(o, s)
#else
#  ifndef OpSIBLING_set
#    define OpSIBLING_set(o, v) OpMORESIB_set((o), (v))
#  endif
#endif
/* sets the sibling or the parent */
#if PERL_VERSION >= 22
/* The sibling with op_moresib, which is set before, else the parent with
   PERL_OP_PARENT (op_sibparent) or NULL */
#define BSET_op_sibling(o, v)  OpMAYBESIB_set(o, (o)->op_moresib ? (v) : NULL, (v))
#else
#define BSET_op_sibling(o, v)  OpMAYBESIB_set(o, v, v)
#endif

/* NOTE: The bytecode header only sanity-checks the bytecode. If a script cares about
 * what version of Perl it's being called under, it should do a 'use 5.006_001' or
 * equivalent. However, since the header includes checks for a match in
 * ByteLoader versions (we can't guarantee forward compatibility), you don't 
 * need to specify one.
 * 	use ByteLoader;
 * is all you need.
 *	-- BKS, June 2000
 * TODO: Want to guarantee backwards compatibility. -- rurban 2008-02
 *       Just need to verify the valid opcode version table (syntax enhancement 8-10 ?), 
 *       the perl opnum table and to define the converters.
 */

/* A custom op of an XS module, registered with its XOP when the module is
   loaded. Its pp function is found by the name of the op. */
static void
bl_op_custom(pTHX_ OP *o, const char *name)
{
#ifdef XopENTRY
    HV * const hv = PL_custom_ops;
    HE *he;
    if (hv) {
        (void)hv_iterinit(hv);
        while ((he = hv_iternext(hv))) {
            const XOP * const xop = INT2PTR(XOP *, SvIV(HeVAL(he)));
            if (xop && (xop->xop_flags & XOPf_xop_name)
                && strEQ(xop->xop_name, name)) {
                /* the key is the pp function, as number */
                o->op_ppaddr = INT2PTR(Perl_ppaddr_t, SvIV(hv_iterkeysv(he)));
                return;
            }
        }
    }
#else
    PERL_UNUSED_ARG(o);
#endif
    Perl_croak(aTHX_ "The custom op %s is not registered: is its module loaded?", name);
}
#define BSET_op_custom(o, arg)	bl_op_custom(aTHX_ (OP*)(o), arg)

/* cperl: the proto of multi subs is loaded as stub. pp_entersub rebuilds
   its dispatcher at the first call, but not goto &multi, \&multi or
   defined &multi. So at the end of the load. */
#if defined(CvMULTIPROTO) && defined(multi_rebuild)
# define BSET_xcv_multi_rebuild(cv) STMT_START {			\
	if (SvTYPE((SV*)(cv)) == SVt_PVCV && CvMULTI((CV*)(cv))	\
	    && !CvROOT((CV*)(cv)))					\
	    (void)multi_rebuild((CV*)(cv));				\
    } STMT_END
#else
# define BSET_xcv_multi_rebuild(cv) NOOP
#endif

/* cperl checks the script of a unicode name also at run-time, with
   Unicode::UCD. Loaded inside of an op, as pp_bless, the stack is moved
   under it: Can't bless non-reference value, or a crash [cperl #491]. */
#define BSET_ucd_scripts(sv) STMT_START {				\
	Perl_load_module(aTHX_ PERL_LOADMOD_NOIMPORT,			\
			 newSVpvs("Unicode::UCD"), NULL);		\
	(void)eval_pv("Unicode::UCD::charscript(0x41)", 0);		\
    } STMT_END

/* $INC{"Foo.pm"} = 1; of a package without a file */
#define BSET_inc_store(sv, arg) STMT_START {				\
	if (arg)							\
	    (void)hv_store(GvHVn(PL_incgv), bstate->bs_pv.pv,		\
			   bstate->bs_pv.cur, SvREFCNT_inc_simple_NN((SV*)(arg)), 0); \
    } STMT_END

/* The lexical hints hash of a cop, %^H at compile-time: caller, and the
   pragmas which look into it at run-time, as less and overloading. */
#if defined(cophh_store_pvn) && defined(CopHINTHASH_set)
# define BSET_cop_hints_store(cop, arg) STMT_START {                     \
    COP * const bl_cop = (COP*)(cop);                                   \
    CopHINTHASH_set(bl_cop, cophh_store_pvn(CopHINTHASH_get(bl_cop),    \
        bstate->bs_pv.pv, bstate->bs_pv.cur, 0, (SV*)(arg),             \
        bl_name_utf8(bstate->bs_pv.pv) ? COPHH_KEY_UTF8 : 0));          \
  } STMT_END
/* A reference of the hash for the cops which share it: not the one of a cop,
   which may be freed with its BEGIN block. */
# define BSET_cop_hints_stx(cop) STMT_START {                            \
    COPHH * const bl_hh = cophh_copy(CopHINTHASH_get((COP*)(cop)));     \
    BSET_OBJ_STOREX((SV*)bl_hh);                                        \
  } STMT_END
# define BSET_cop_hints_copy(cop, arg) STMT_START {                      \
    COP * const bl_cop = (COP*)(cop);                                   \
    cophh_free(CopHINTHASH_get(bl_cop));                                \
    CopHINTHASH_set(bl_cop, cophh_copy((COPHH*)(arg)));                 \
  } STMT_END
#else
# define BSET_cop_hints_store(cop, arg) NOOP
# define BSET_cop_hints_stx(cop)        BSET_OBJ_STOREX((SV*)NULL)
# define BSET_cop_hints_copy(cop, arg)  NOOP
#endif

/* The value of a constant sub, an XSUB. Its function is not exported:
   as const_sv_xsub and const_av_xsub of op.c. Without it a call which
   is not inlined, as &PI or \&PI, died with Undefined subroutine. */
static void
bl_const_sv_xsub(pTHX_ CV* cv)
{
    dXSARGS;
    SV *const sv = MUTABLE_SV(XSANY.any_ptr);
    PERL_UNUSED_ARG(items);
    if (!sv)
        XSRETURN(0);
    EXTEND(sp, 1);
    ST(0) = sv;
    XSRETURN(1);
}
static void
bl_const_av_xsub(pTHX_ CV* cv)
{
    dXSARGS;
    AV * const av = MUTABLE_AV(XSANY.any_ptr);
    SP -= items;
    if (SvRMAGICAL(av))
        Perl_croak(aTHX_ "Magical list constants are not supported");
    if (GIMME_V != G_ARRAY) {
        EXTEND(SP, 1);
        ST(0) = sv_2mortal(newSViv((IV)AvFILLp(av)+1));
        XSRETURN(1);
    }
    EXTEND(SP, AvFILLp(av)+1);
    Copy(AvARRAY(av), &ST(0), AvFILLp(av)+1, SV *);
    XSRETURN(AvFILLp(av)+1);
}
#define BSET_xcv_xsubany(cv, arg)  STMT_START {                         \
    CvXSUBANY((CV*)(cv)).any_ptr = (void*)(arg);                        \
    if (arg)                                                            \
        CvXSUB((CV*)(cv)) = SvTYPE((SV*)(arg)) == SVt_PVAV              \
            ? bl_const_av_xsub : bl_const_sv_xsub;                      \
  } STMT_END

/* cperl class field accessor, made by the class. Its XSUBs are exported
   since cperl 5.32, with the field infos. */
#ifdef HvFIELDINFO
PERL_CALLCONV void Perl_Mu_sv_xsub(pTHX_ CV* cv);
PERL_CALLCONV void Perl_Mu_av_xsub(pTHX_ CV* cv);
#define BSET_xcv_mu_xsub(cv, arg)  STMT_START {                          \
    CvXSUB((CV*)(cv)) = ((arg) & 1) ? Perl_Mu_av_xsub : Perl_Mu_sv_xsub; \
    CvXSUBANY((CV*)(cv)).any_u32 = (U32)(arg) >> 1;                     \
    CvISXSUB_on((CV*)(cv));                                             \
  } STMT_END
#else
#define BSET_xcv_mu_xsub(cv, arg)  \
    Perl_croak(aTHX_ "No class field accessors in this perl")
#endif

/* cperl native classes: the C layout, computed at compile-time from the
   pad of the class block */
#ifdef HvAUXf_NATIVE
static U16 bc_native_field;
#define BcNATIVE(hv)  HvAUX((HV*)(hv))->xhv_aux_native
#define BSET_xhv_native_new(hv, arg)  STMT_START {                      \
    NATIVE_LAYOUT * const l = (NATIVE_LAYOUT*)PerlMemShared_calloc(1,   \
        STRUCT_OFFSET(NATIVE_LAYOUT, fields)                            \
        + ((arg) ? (arg) : 1) * sizeof(struct native_field));           \
    l->nfields = (U16)(arg);                                            \
    if (!SvOOK(hv)) { hv_iterinit((HV*)(hv)); SvOOK_on(hv); }           \
    if (BcNATIVE(hv))                                                   \
        PerlMemShared_free(BcNATIVE(hv));                               \
    BcNATIVE(hv) = l;                                                   \
    bc_native_field = 0;                                                \
  } STMT_END
#define BSET_xhv_native_size(hv, arg)   BcNATIVE(hv)->size = (U32)(arg)
#define BSET_xhv_native_align(hv, arg)  BcNATIVE(hv)->align = (U16)(arg)
#define BSET_xhv_native_field(hv, arg)  bc_native_field = (U16)(arg)
#define BSET_xhv_native_offset(hv, arg) \
    BcNATIVE(hv)->fields[bc_native_field].offset = (U32)(arg)
#define BSET_xhv_native_fsize(hv, arg)  \
    BcNATIVE(hv)->fields[bc_native_field].size = (U16)(arg)
#define BSET_xhv_native_ftype(hv, arg)  \
    BcNATIVE(hv)->fields[bc_native_field].type = (U8)(arg)
#define BSET_xhv_native_klass(hv, arg)  \
    BcNATIVE(hv)->fields[bc_native_field].klass = (HV*)(arg)
#else
#define BSET_xhv_native_new(hv, arg)    \
    Perl_croak(aTHX_ "No native classes in this perl")
#define BSET_xhv_native_size(hv, arg)   BSET_xhv_native_new(hv, 0)
#define BSET_xhv_native_align(hv, arg)  BSET_xhv_native_new(hv, 0)
#define BSET_xhv_native_field(hv, arg)  BSET_xhv_native_new(hv, 0)
#define BSET_xhv_native_offset(hv, arg) BSET_xhv_native_new(hv, 0)
#define BSET_xhv_native_fsize(hv, arg)  BSET_xhv_native_new(hv, 0)
#define BSET_xhv_native_ftype(hv, arg)  BSET_xhv_native_new(hv, 0)
#define BSET_xhv_native_klass(hv, arg)  BSET_xhv_native_new(hv, 0)
#endif

/* cperl extern subs: the C function and the ffi call are found and
   prepared again, as by attributes. With :native($lib) its library. */
#ifdef CVf_EXTERN
#define BSET_xcv_sigop(cv, arg)  (CvSIGOP((CV*)(cv)) = (UNOP_AUX*)(arg))
#define BSET_xcv_ffi_lib(cv, arg)	bl_ffi_lib(aTHX_ (CV*)(cv), arg)
#define BSET_xcv_ffi_symbol(cv, arg)	bl_ffi_symbol(aTHX_ (CV*)(cv), arg)
#ifdef I_DLFCN
#include <dlfcn.h>
#endif
static void
bl_ffi_lib(pTHX_ CV *cv, const char *lib)
{
#ifdef I_DLFCN
    void * const h = dlopen(lib, RTLD_LAZY|RTLD_GLOBAL);
    if (h && !CvXFFI(cv)) {
        CvFFILIB(cv) = PTR2IV(h);
        CvFLAGS(cv) |= CVf_FFILIB_HANDLE;
    }
#endif
}
/* The prototype slot is left empty, as before the attributes are applied:
   the BEGIN block of use attributes runs again and sets it with :symbol(),
   which croaks if set. */
static void
bl_ffi_symbol(pTHX_ CV *cv, const char *sym)
{
    dSP;
    if (CvXFFI(cv))
        return;
    /* :symbol() sets the prototype slot, and croaks if set */
    SvPV_set(cv, NULL);
    SvCUR_set(cv, 0);
    SvLEN_set(cv, 0);
    SvIsCOW_off(cv);
    ENTER;
    SAVETMPS;
    PUSHMARK(SP);
    mXPUSHs(newRV_inc((SV*)cv));
    mXPUSHs(Perl_newSVpvf(aTHX_ "symbol(%s)", sym));
    PUTBACK;
    call_pv("attributes::_modify_attrs", G_DISCARD);
    FREETMPS;
    LEAVE;
    SvPV_set(cv, NULL);
    SvCUR_set(cv, 0);
    SvIsCOW_off(cv);
}
#else
#define BSET_xcv_sigop(cv, arg)	\
    Perl_croak(aTHX_ "No extern subs in this perl")
#define BSET_xcv_ffi_lib(cv, arg)	BSET_xcv_sigop(cv, 0)
#define BSET_xcv_ffi_symbol(cv, arg)	BSET_xcv_sigop(cv, 0)
#endif

#define HEADER_FAIL(f)	\
	Perl_croak(aTHX_ "ERROR Invalid bytecode: " f)
#define HEADER_FAIL1(f, arg1)	\
	Perl_croak(aTHX_ "ERROR Invalid bytecode: " f, arg1)
#define HEADER_FAIL2(f, arg1, arg2)	\
	Perl_croak(aTHX_ "ERROR Invalid bytecode: " f, arg1, arg2)
#define HEADER_WARN(f)	\
	Perl_warn(aTHX_ "WARNING Convert bytecode: " f)
#define HEADER_WARN1(f, arg1)	\
	Perl_warn(aTHX_ "WARNING Convert bytecode: " f, arg1)
#define HEADER_WARN2(f, arg1, arg2)	\
	Perl_warn(aTHX_ "WARNING Convert bytecode: " f, arg1, arg2)

/*
 * Local variables:
 *   c-indent-level: 4
 * End:
 * vim: expandtab shiftwidth=4:
 */
