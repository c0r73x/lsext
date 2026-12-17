#!/usr/bin/env zsh
# Rough timing of lsext against other ls implementations.
# Usage: ./test.sh [dir]   (zsh: relies on its `time` keyword and TIMEFMT)

if [[ $OSTYPE == darwin* && -d /opt/zerobrew/include ]]; then
    dir=${1:-/opt/zerobrew/include}
else
    dir=${1:-/usr/include}
fi
here=${0:A:h}
TIMEFMT='%U user %S system %P cpu %*E total'

# bench <label> <command...>: time the command, discarding its output
bench() {
    local label=$1; shift
    if [[ ! -x $1 ]] && (( ! $+commands[$1] )); then
        print -r -- "-- $label: skipped, $1 not found --"
        return
    fi
    print -r -- "-- $label --"
    { time ("$@" >/dev/null 2>&1) } 2>&1
}

is_gnu_ls() { "$1" --version 2>/dev/null | grep -q GNU }

bench "ls++ -LhFXl --potsf $dir" ls++ -LhFXl --potsf $dir

# GNU ls: on macOS usually installed as gls (coreutils)
gnu_ls=
for c in ls gls; do
    if (( $+commands[$c] )) && is_gnu_ls $commands[$c]; then
        gnu_ls=$commands[$c]
        break
    fi
done
if [[ -n $gnu_ls ]]; then
    bench "$gnu_ls -LhFXl --group-directories-first $dir" \
        $gnu_ls -LhFXl --color=always --group-directories-first $dir
else
    print -r -- "-- GNU ls: skipped, neither ls nor gls is GNU coreutils --"
fi

if is_gnu_ls /bin/ls; then
    [[ /bin/ls == $gnu_ls ]] || bench "/bin/ls -LhFXl --group-directories-first $dir" \
        /bin/ls -LhFXl --color=always --group-directories-first $dir
else
    bench "/bin/ls -LhFlG $dir" env CLICOLOR_FORCE=1 /bin/ls -LhFlG $dir
fi

bench "lsext -N -Lnl $dir" lsext -N -Lnl $dir
bench "build/lsext -N -Lnl $dir" $here/build/lsext -N -Lnl $dir
