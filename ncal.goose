// ncal and cal: display a calendar and the date of Easter.
//
// A port of the BSD utilities, Copyright (c) 1997 Wolfgang Helbig; see
// LICENSE-BSD. This file has the command line; the program behaves like cal if
// it is invoked by a name that starts with that.

import os;
import std;
import calendar;
import easter;
import reform;
import system;
import names;
import render;

let USAGE = """
    Usage: cal [general options] [-hjy] [[month] year]
           cal [general options] [-hj] [-m month] [year]
           ncal [general options] [-hJjpwy] [-s country_code] [[month] year]
           ncal [general options] [-hJeo] [year]
    General options: [-NC3] [-A months] [-B months]
    For debug the highlighting: [-H yyyy-mm-dd] [-d yyyy-mm]

    """;

let OPTIONS = "3A:B:Cd:eH:hjJm:Nops:wy";
let NCAL_OPTIONS = "Jeopsw";

fn usage() {
    write_stderr(USAGE);
    exit(EX_USAGE);
}

struct Flags {
    cal:             bool,
    reform:          i32,
    julian_calendar: bool,
    day_of_year:     bool,
    whole_year:      bool,
    weeks:           bool,
    easter:          bool,
    orthodox:        bool,
    no_highlight:    bool,
    three_months:    bool,
    before:          i64,           // 0 if not given, as after
    after:           i64,
    has_month:       bool,
    month:           const u8[:],
    has_today:       bool,          // -d, of which only y and m are used
    today:           Date,
    has_highlight:   bool,
    highlight:       Date,
}

// Parses a leading decimal number like strtol(3), skipping white space.
// Returns it, the rest, and whether there were any digits. Numbers beyond any
// range of interest are cut off, but stay large.
fn parse_number(s: const u8[:]) -> i64, const u8[:], bool {
    var i = 0;
    while i < s.len && (s[i] == ' ' || (s[i] >= '\t' && s[i] <= '\r')) { i++; }
    let negative = i < s.len && s[i] == '-';
    if i < s.len && (s[i] == '-' || s[i] == '+') { i++; }
    let start = i;
    var n = 0;
    while i < s.len && is_digit(s[i]) {
        if n < 1_000_000_000_000 { n = n * 10 + (s[i] - '0'); }
        i++;
    }
    return if negative { -n } else { n }, s[i..], i > start;
}

fn is_digit(c: u8) -> bool { c >= '0' && c <= '9' }

// The number of a -A or -B option.
fn parse_count(s: const u8[:], option: const u8[:]) -> i64 {
    let n, rest, ok = parse_number(s);
    if !ok || rest.len > 0 || n < 1 || n > 0x7fff_ffff {
        fail(str("Argument to ", option, " must be positive"));
    }
    return n;
}

fn parse_year(s: const u8[:]) -> i32 {
    let y, rest, ok = parse_number(s);
    if !ok || rest.len > 0 || y < 1 || y > 9999 { fail(str("year `", s, "' not in range 1..9999")); }
    return y as i32;
}

// Parses a month's name or number into a year and month. After a number, f or
// p stand for the following or preceding such month, relative to month m of
// year y, or to the same month if m is 0.
fn parse_month(s: const u8[:], y: i32, m: i32) -> i32, i32 {
    let number, suffix, ok = parse_number(s);
    if ok && number >= 1 && number <= 12 {
        let n = number as i32;
        let reference = if m == 0 { n } else { m };
        if suffix.len == 0 { return y, n; }
        if suffix == "f" || suffix == "F" { return if n <= reference { y + 1 } else { y }, n; }
        if suffix == "p" || suffix == "P" { return if n >= reference { y - 1 } else { y }, n; }
    }
    let n = parse_month_name(s);
    if n == 0 { fail(str(s, " is neither a month number (1..12) nor a name")); }
    return y, n;
}

// The value of a field of a date, or 0 if it isn't a number.
fn parse_field(s: const u8[:]) -> i32 {
    for c in s { if !is_digit(c) { return 0; } }
    let n, _, _ = parse_number(s);
    return n as i32;
}

// Parses yyyy-mm, or yyyy-m. Returns a date on the first, and whether it is
// valid.
fn parse_year_month(s: const u8[:]) -> Date, bool {
    if s.len < 6 || s.len > 7 || s[4] != '-' { return Date { 0, 0, 0 }, false; }
    let date = Date { parse_field(s[..4]), parse_field(s[5..]), 1 };
    return date, date.y > 0 && valid_fields(date);
}

fn parse_current_month(s: const u8[:]) -> Date {
    let date, ok = parse_year_month(s);
    if !ok { fail(str(s, ": invalid month, expected yyyy-mm")); }
    return date;
}

fn parse_date(s: const u8[:]) -> Date {
    if s.len == 10 && s[7] == '-' {
        let month, ok = parse_year_month(s[..7]);
        let date = Date { month.y, month.m, parse_field(s[8..]) };
        if ok && date_exists(BRITISH, date) { return date; }
    }
    fail(str(s, ": invalid date, expected yyyy-mm-dd"));
}

// All countries in two columns, with the default marked by an asterisk.
fn put_countries(out: u8[>..]&, default_country: i64) {
    fn put_country(i: i64) {
        let c = COUNTRIES[i];
        out.push(if i == default_country { '*' } else { ' ' });
        format(out, c.code, " ", c.name);
        blanks(out, 15 - c.name.len);
        format_int(out, c.last_julian.y, 10, 4);
        out.push('-');
        format_int(out, c.last_julian.m, 10, 2, '0');
        out.push('-');
        format_int(out, c.last_julian.d, 10, 2, '0');
    }
    let rows = (COUNTRIES.len + 1) / 2;
    for i in rows {
        put_country(i);
        if i + rows < COUNTRIES.len {
            blanks(out, 5);
            put_country(i + rows);
        }
        out.push('\n');
    }
}

fn put_easter(out: u8[>..]&, y: i32, julian_calendar: bool, orthodox: bool) {
    // Before 1583 there was only the orthodox easter.
    let date = if !orthodox && y >= 1583 { western_easter(y) }
               else if julian_calendar { day_to_julian(orthodox_easter(y)) }
               else { day_to_gregorian(orthodox_easter(y)) };
    ncal_strftime(if ncal_day_first() { "%e %B %Y" } else { "%B %e %Y" }, date.y, date.m, date.d, 0, out);
    out.push('\n');
}

// Parses the options as getopt(3) does: they stop at the first operand or
// after "--". Returns the index of the first operand.
fn parse_options(argv: u8[:][>..]&, f: Flags&, country: i64, out: u8[>..]&) -> i64 {
    var next = 1;
    while next < argv.len {
        let arg = argv[next];
        if arg.len < 2 || arg[0] != '-' { break; }
        next++;
        if arg == "--" { break; }

        // Several options may share an argument. The value of one is the rest
        // of the argument, or else the next argument.
        var at = 1;
        while at < arg.len {
            let option = arg[at];
            at++;
            let spec = position(OPTIONS, option);
            if spec < 0 || option == ':' {
                var message: u8[>..] = [];
                message.append("illegal option -- ");
                message.push(option);
                complain(invocation, message);
                usage();
            }
            var value: const u8[:] = "";
            if spec + 1 < OPTIONS.len && OPTIONS[spec + 1] == ':' {
                if at < arg.len {
                    value = arg[at..];
                    at = arg.len;
                } else if next < argv.len {
                    value = argv[next];
                    next++;
                } else {
                    var message: u8[>..] = [];
                    message.append("option requires an argument -- ");
                    message.push(option);
                    complain(invocation, message);
                    usage();
                }
            }
            if f.cal && contains(NCAL_OPTIONS, option) { usage(); }

            match option {
                '3' => { f.three_months = true; },
                'A' => {
                    if f.after > 0 { fail("Double -A specified"); }
                    f.after = parse_count(value, "-A");
                },
                'B' => {
                    if f.before > 0 { fail("Double -B specified"); }
                    f.before = parse_count(value, "-B");
                },
                'C' => { f.cal = true; },
                'N' => { f.cal = false; },
                'd' => { f.today = parse_current_month(value); f.has_today = true; },
                'H' => { f.highlight = parse_date(value); f.has_highlight = true; },
                'h' => { f.no_highlight = true; },
                'j' => { f.day_of_year = true; },
                'm' => {
                    if f.has_month { fail("Double -m specified"); }
                    f.month = value;
                    f.has_month = true;
                },
                'y' => { f.whole_year = true; },
                'J' => { f.reform = NEVER; f.julian_calendar = true; },
                'e' => { f.easter = true; },
                'o' => { f.easter = true; f.orthodox = true; },
                'p' => {
                    // Takes effect right away, whatever follows.
                    put_countries(out, country);
                    flush(out);
                    exit(0);
                },
                's' => {
                    let c = country_by_code(value);
                    if c < 0 { fail(str(value, ": invalid country code")); }
                    f.reform = country_reform(c);
                },
                'w' => { f.weeks = true; },
                _ => {},
            }
        }
    }
    return next;
}

fn main() {
    let locale_error = ncal_init();
    let argv = args();
    invocation.append(if argv.len > 0 { argv[0] } else { "ncal" });
    if locale_error != 0 {
        var message: u8[>..] = [];
        message.append("setlocale: ");
        ncal_strerror(locale_error, message);
        complain(program_name(), message);
    }

    var out:    u8[>..] = [];
    var locale: u8[>..] = [];
    ncal_time_locale(locale);
    let country = country_by_locale(locale);
    var f = Flags { cal: starts_with(program_name(), "cal"), reform: country_reform(country), .. };
    let operands = argv[parse_options(argv, f, country, out)..];
    if operands.len > 2 || (operands.len == 2 && f.easter) { usage(); }

    // The month m is the one that a relative month is compared to.
    var today: Date = f.today;
    if !f.has_today { ncal_today(today); }
    let given_year = operands.len > 0;
    let given_month = operands.len == 2;
    var y = if given_year { parse_year(operands[operands.len - 1]) } else { today.y };
    var m: i32 = if given_year { 0 } else { today.m };
    let one_month = given_month || f.has_month;
    if one_month { y, m = parse_month(if given_month { operands[0] } else { f.month }, y, m); }

    let has_range = f.after > 0 || f.before > 0;
    if f.three_months && has_range { fail("-3 together with -A and -B is not supported."); }
    if f.three_months && f.whole_year { fail("-3 together with -y is not supported."); }
    if f.three_months && given_year && !one_month {
        fail("-3 together with a given year but no given month is not supported.");
    }
    if f.has_month && given_month { fail("-m together with a given month is not supported."); }
    if f.whole_year && f.has_month { fail("-y together with -m is not supported."); }
    if f.whole_year && given_month { fail("-y together a given month is not supported."); }
    if f.whole_year && has_range { fail("-y together a -A or -B is not supported."); }

    if f.easter {
        if y < 1 || y > 9999 { fail("Easter year not in range 1..9999"); }
        put_easter(out, y, f.julian_calendar, f.orthodox);
        flush(out);
        return;
    }

    var before = f.before;
    var after = f.after;
    if f.whole_year || (given_year && !one_month) {
        m = 1;
        if after == 0 { after = 11; }
    } else if f.three_months {
        before = 1;
        after = 1;
    }
    // Day numbers start in March of year zero; the end is arbitrary.
    let first = month_index(y, m) - before;
    let last = month_index(y, m) + after;
    if first < month_index(0, 3) || last > month_index(99999, 12) {
        fail("months not in range 0-03..99999-12");
    }

    var on:  u8[>..] = [];
    var off: u8[>..] = [];
    var highlight = no_day;
    var standout = false;
    if !f.no_highlight && ncal_is_terminal() {
        var date = f.highlight;
        if !f.has_highlight { ncal_today(date); }
        highlight = date_to_day(BRITISH, date);
        standout = ncal_standout(on, off);
    }
    let style = Style {
        cal:         f.cal,
        reform:      if f.cal { BRITISH } else { f.reform },
        day_of_year: f.day_of_year,
        weeks:       f.weeks,
        highlight:   highlight,
        standout:    standout,
        on:          on,
        off:         off,
    };
    put_months(out, style, first as i32, last as i32);
    flush(out);
}
