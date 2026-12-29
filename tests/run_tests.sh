#!/bin/sh
# Black-box tests for ncal and cal.
#
# Usage: run_tests.sh [directory with ncal and cal]
# Defaults to the repo root. Runs in the C locale unless a test says otherwise.

set -u

bin=${1:-$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)}
bin=$(CDPATH= cd -- "$bin" && pwd) || exit 2
for program in ncal cal; do
    if [ ! -x "$bin/$program" ]; then
        echo "error: not found or not executable: $bin/$program (run make)" >&2
        exit 2
    fi
done

work=$(mktemp -d) || exit 2
trap 'rm -rf "$work"' EXIT
export LC_ALL=C
passed=0
failed=0

# result NAME STATUS: counts a test that passed if STATUS is 0.
result() {
    if [ "$2" = 0 ]; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
        echo "FAIL $1"
    fi
}

# check PROGRAM ARGS... <expected: stdout is exactly as given, and no errors.
# A '|' at the end of a line only makes trailing blanks visible. Don't pipe
# into this: it would run in a subshell and its result would be lost.
check() {
    name=$*
    program=$1
    shift
    sed 's/|$//' >"$work/expected"
    "$bin/$program" "$@" >"$work/out" 2>"$work/err"
    status=$?
    [ "$status" = 0 ] && [ ! -s "$work/err" ] && cmp -s "$work/expected" "$work/out"
    status=$?
    [ "$status" = 0 ] || diff "$work/expected" "$work/out"
    result "$name" "$status"
}

# title EXPECTED PROGRAM ARGS...: the first line, without outer blanks.
title() {
    expected=$1
    program=$2
    shift 2
    actual=$("$bin/$program" "$@" 2>&1 | sed -n '1{s/^ *//;s/ *$//;p;}')
    [ "$actual" = "$expected" ]
    result "$program $*: got '$actual', expected '$expected'" $?
}

# error EXPECTED PROGRAM ARGS...: exits 64 with this text on stderr only.
error() {
    expected=$1
    program=$2
    shift 2
    "$bin/$program" "$@" >"$work/out" 2>"$work/err"
    status=$?
    [ "$status" = 64 ] && [ ! -s "$work/out" ] && grep -qF -- "$expected" "$work/err"
    result "error of $program $*" $?
}

# same "PROGRAM ARGS" "PROGRAM ARGS": both print the same.
same() {
    # shellcheck disable=SC2086
    (cd "$bin" && ./$1) >"$work/one" 2>&1
    # shellcheck disable=SC2086
    (cd "$bin" && ./$2) >"$work/two" 2>&1
    [ -s "$work/one" ] && cmp -s "$work/one" "$work/two"
    result "$1 = $2" $?
}

check ncal -w 9 1752 <<'END'
    September 1752    |
Mo    18 25         |
Tu  1 19 26         |
We  2 20 27         |
Th 14 21 28         |
Fr 15 22 29         |
Sa 16 23 30         |
Su 17 24            |
      38 39         |
END
for command in "cal" "ncal -C"; do
    # shellcheck disable=SC2086
    check $command 9 1752 <<'END'
   September 1752     |
Su Mo Tu We Th Fr Sa  |
       1  2 14 15 16  |
17 18 19 20 21 22 23  |
24 25 26 27 28 29 30  |
                      |
                      |
                      |
END
done
check cal -j 12 2024 <<'END'
       December 2024         |
 Su  Mo  Tu  We  Th  Fr  Sa  |
336 337 338 339 340 341 342  |
343 344 345 346 347 348 349  |
350 351 352 353 354 355 356  |
357 358 359 360 361 362 363  |
364 365 366                  |
                             |
END

title "December 2023     January 2024      February 2024" ncal -3 1 2024
title "February 2024     March 2024" ncal -A1 -d 2024-02
title "January 2024      February 2024" ncal -B1 feb 2024
title "August 1999" cal -m 8 1999
title "2024" cal 2024
title "February 2020" ncal -d 2020-2
title "March 2023" ncal -m 3p -d 2024-02
title "January 2025" ncal -m 1f -d 2024-12
title "March 2025" ncal 3f 2024
title "March 2023" ncal -m 3p 2024

check ncal -e 2024 <<'END'
March 31 2024
END
check ncal -Je 2024 <<'END'
March 31 2024
END
check ncal -o 2024 <<'END'
May  5 2024
END
check ncal -Jo 2024 <<'END'
April 22 2024
END
same "ncal -e 1500" "ncal -o 1500"

error "ncal: year \`0' not in range 1..9999" ncal 0
error "year \`10000'" ncal 10000
error "year \`4294967297'" ncal 4294967297
error "year \`2024x'" ncal 2024x
error "ncal: 13 is neither a month number (1..12) nor a name" ncal 13 2000
error "5x is neither" ncal 5x 2000
error "Mayhem is neither" ncal Mayhem 2024
error "ncal: XX: invalid country code" ncal -s XX
error "illegal option -- Z" ncal -Z
error "option requires an argument -- A" ncal -A
error "Usage: cal" ncal -e 4 2000
error "Usage: cal" cal -w
error "Usage: cal" cal -wN
error "Usage: cal" ncal -Cw
error "ncal: -3 together with -y is not supported." ncal -3 -y
error "Argument to -A must be positive" ncal -A0
error "Argument to -A must be positive" ncal -A2147483648
error "Argument to -B must be positive" ncal -B2x
error "months not in range" ncal -B99999
error "months not in range" ncal -A2147483647
error "2020: invalid month" ncal -d 2020
error "invalid month" ncal -d 2024-02junk 2024
for date in 2024-02-31 2023-02-29 1752-09-03 1752-09-13 2024x02-12 2024-02-12x; do
    error "$date: invalid date" ncal -H "$date"
done
for date in 2024-02-29 1752-09-02 1752-09-14 1700-02-29; do
    title "February 2024" ncal -H "$date" 2 2024
done

same "cal -Nw 3 2024" "ncal -w 3 2024"
same "ncal -wC 3 2024" "cal 3 2024"
same "ncal -JsGB 3 2024" "ncal -sGB 3 2024"
same "ncal -sGB -J 3 2024" "ncal -J 3 2024"
same "ncal -pZ" "ncal -p"

# Julian days in year zero, which is a leap year.
"$bin/ncal" -j -B10 1 1 >"$work/out"
grep -q '^Mo  61' "$work/out" && grep -q ' 366 ' "$work/out"
result "days of year zero" $?

# A closed pipe is not an error.
"$bin/ncal" -A100000 2000 2>"$work/err" | head -1 >/dev/null
[ ! -s "$work/err" ]
result "closed pipe" $?
if [ -c /dev/full ]; then
    "$bin/ncal" 2000 >/dev/full 2>"$work/err"
    [ $? = 1 ] && grep -q '^ncal: stdout: ' "$work/err"
    result "full disk" $?
fi

# script(1) supplies a real terminal.
in_terminal() {
    if [ "$(uname)" = Linux ]; then
        TERM=xterm script -qec "$*" /dev/null </dev/null
    else
        TERM=xterm script -q /dev/null "$@" </dev/null
    fi | tr -d '\r' | sed "1s/^^D$(printf '\010\010')//"
}
escape=$(printf '\033')
for program in ncal cal; do
    "$bin/$program" 2 2024 >"$work/plain"
    sed "s/15/$escape[7m15$escape[27m/" "$work/plain" >"$work/expected"
    in_terminal "$bin/$program" -H 2024-02-15 2 2024 >"$work/out"
    cmp -s "$work/expected" "$work/out"
    result "$program highlights" $?
    in_terminal "$bin/$program" -h -H 2024-02-15 2 2024 >"$work/out"
    cmp -s "$work/plain" "$work/out"
    result "$program -h" $?
done

# Locales are optional.
has_locale() { locale -a 2>/dev/null | grep -qiE "^$1\.utf-?8$"; }
if has_locale ja_JP; then
    LC_ALL=ja_JP.UTF-8 "$bin/ncal" -A1 5 2000 >"$work/out"
    [ "$(sed -n 2p "$work/out")" = "月  1  8 15 22 29        5 12 19 26   " ]
    result "wide weekdays" $?
fi
if has_locale de_DE; then
    [ "$(LC_ALL=de_DE.UTF-8 "$bin/ncal" -e 2024)" = "31 März 2024" ]
    result "German date" $?
    LC_ALL=de_DE.UTF-8 "$bin/ncal" März 2024 | grep -q 'März 2024'
    result "German month" $?
fi

echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
