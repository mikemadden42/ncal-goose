#!/bin/sh
# Compares the output of ncal and cal with those of another implementation,
# such as the Rust port: stdout, stderr and exit status.
#
# Usage: compare.sh directory-with-other-ncal-and-cal

set -u

ours=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
theirs=$(CDPATH= cd -- "${1:?usage: compare.sh directory}" && pwd) || exit 2
work=$(mktemp -d) || exit 2
trap 'rm -rf "$work"' EXIT
cases=0
differ=0

compare() {
    program=$1
    shift
    # The same relative name, as it is part of some messages.
    (cd "$ours" && "./$program" "$@" >"$work/1" 2>&1; echo "exit $?" >>"$work/1")
    (cd "$theirs" && "./$program" "$@" >"$work/2" 2>&1; echo "exit $?" >>"$work/2")
    cases=$((cases + 1))
    if ! cmp -s "$work/1" "$work/2"; then
        differ=$((differ + 1))
        echo "DIFFERS LC_ALL=$LC_ALL $program $*"
    fi
}

export LC_ALL=en_US.UTF-8
for year in 1 4 100 1500 1582 1583 1584 1700 1752 1753 1900 1918 1924 2000 2024 9998 9999; do
    for option in -y -j -w -jw -J -Jw -e -o -Jo -Je -sRU -A2 -B2; do
        compare ncal "$option" "$year"
    done
    for option in -y -j -A2 -B2 -w; do compare cal "$option" "$year"; done
done
for LC_ALL in $(locale -a); do
    compare ncal -p
    compare ncal -e 2024
    for program in ncal cal; do
        compare "$program" 2024
        compare "$program" -j -3 9 1918
    done
done

echo "$cases cases, $differ differ"
[ "$differ" = 0 ]
