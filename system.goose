// The C library functions behind the program, from ncal_sys.c, and the two
// ways to write: messages to stderr, and calendars to stdout.

import os;
import calendar;

extern fn ncal_init() -> i32;
extern fn ncal_strerror(code: i32, out: u8[>..]&);
extern fn ncal_time_locale(out: u8[>..]&);
extern fn ncal_strftime(spec: const u8[:], y: i32, m: i32, d: i32, wday: i32, out: u8[>..]&);
extern fn ncal_day_first() -> bool;
extern fn ncal_parse_month(name: const u8[:]) -> i32;
extern fn ncal_capitalize(name: const u8[:], out: u8[>..]&) -> bool;
extern fn ncal_shorten(name: const u8[:], columns: i32, out: u8[>..]&) -> bool;
extern fn ncal_columns(text: const u8[:]) -> i32;
extern fn ncal_today(date: Date&);
extern fn ncal_is_terminal() -> bool;
extern fn ncal_standout(on: u8[>..]&, off: u8[>..]&) -> bool;
extern fn ncal_write(data: const u8[:]) -> i32;

// EX_USAGE from sysexits.h.
let EX_USAGE = 64;

// The program's name as it was invoked, and without its directory.
var invocation: u8[>..];

fn program_name() -> const u8[:] {
    var start = invocation.len;
    while start > 0 && invocation[start - 1] != '/' { start--; }
    return invocation[start..];
}

fn complain(name: const u8[:], message: const u8[:]) { write_stderr(str(name, ": ", message, "\n")); }

// Reports a bad value or combination of options and exits.
fn fail(message: const u8[:]) {
    complain(program_name(), message);
    exit(EX_USAGE);
}

// Writes the output so far to stdout, and empties the buffer. Exits if that
// fails, quietly when the reader has closed the pipe.
fn flush(out: u8[>..]&) {
    let err = ncal_write(out);
    if err != 0 {
        if err < 0 { exit(0); }
        var message: u8[>..] = [];
        message.append("stdout: ");
        ncal_strerror(err, message);
        complain(program_name(), message);
        exit(1);
    }
    out.clear();
}
