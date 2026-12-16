#!/bin/sh
# Coro with the distroprefs patches, for t/issue293.t and t/issue369.t.
# install-coro.sh [cpanm args]
# Unpatched it does not work with 5.24+: cancel must unwind the contexts
# before the savestack, and with -d the start CV must be passed as RV.
set -e
V=6.57
PREFS=https://raw.githubusercontent.com/rurban/distroprefs/02133e1559d2fc2a6096d1f4cdc9c04ce6ed0043
PATCHES=$PREFS/sources/authors/id/R/RU/RURBAN/patches
TMP=${RUNNER_TEMP:-/tmp}

cd "$TMP"
rm -rf Coro-$V
curl -sSL https://cpan.metacpan.org/authors/id/M/ML/MLEHMANN/Coro-$V.tar.gz | tar xz
cd Coro-$V
# version guarded, also for perl5
curl -sSL $PATCHES/Coro-$V-cperl.patch | patch -p1
if perl -e 'exit($] >= 5.024 ? 0 : 1)'; then
    curl -sSL $PATCHES/Coro-$V-rv.patch | patch -p1
fi
# C23 (gcc 15): nvtime is declared with (), the Time::HiRes NVtime takes no
# args. With threads: error: too many arguments to function 'nvtime'
sed -i.bak 's/RETVAL = nvtime (aTHX);/RETVAL = nvtime ();/' Coro/State.xs
if ! PERL_CANARY_STABILITY_NOPROMPT=1 cpanm --notest "$@" .; then
    tail -n 60 "$HOME/.cpanm/build.log"
    exit 1
fi
