// Names of months and weekdays in the user's locale.
//
// Text is kept as bytes, as the locale's encoding need not be UTF-8.

import std;
import system;
import width;

// A name along with the number of terminal columns it takes.
struct Name { text: u8[..512], width: i64 }

// The width of text that is not UTF-8 is up to the C library.
fn name_width(text: const u8[:]) -> i64 {
    let width = utf8_width(text);
    if width >= 0 { return width; }
    let columns = ncal_columns(text);
    return if columns >= 0 { columns } else { text.len };
}

// Full names of the months, capitalized. This is the form used without a day,
// which differs from the one in dates in some languages.
fn month_names() -> Name[>..] {
    var names: Name[>..] = [];
    for m: i32 in 1..13 {
        var plain: u8[>..] = [];
        ncal_strftime("%OB", 1900, m, 0, 0, plain);
        var capitalized: u8[>..] = [];
        if ncal_capitalize(plain, capitalized) {
            names.push(Name { capitalized, name_width(capitalized) });
        } else {
            names.push(Name { plain, plain.len });
        }
    }
    return names;
}

// Names of the weekdays from Monday, all of the same width. They are the usual
// two-column abbreviations if those distinguish all seven days.
fn weekday_names() -> Name[>..] {
    var names = weekday_labels("%a", true);
    if !distinct_names(names) { names = weekday_labels("%a", false); }
    if !distinct_names(names) { names = weekday_labels("%A", false); }

    var width = 2;
    for name in names { width = max(width, name.width); }
    var padded: Name[>..] = [];
    for name in names {
        var text: u8[..512] = [];
        for i in width - name.width { text.push(' '); }
        text.append(name.text);
        padded.push(Name { text, width });
    }
    return padded;
}

fn distinct_names(names: const Name[:]) -> bool {
    for name, i in names {
        for other in names[..i] { if name == other { return false; } }
    }
    return true;
}

fn weekday_labels(spec: const u8[:], shorten: bool) -> Name[>..] {
    var labels: Name[>..] = [];
    for i: i32 in 0..7 {
        var name: u8[>..] = [];
        ncal_strftime(spec, 1900, 1, 0, (i + 1) % 7, name);
        // LC_CTYPE can treat each byte of an LC_TIME UTF-8 name as a
        // character, so handle UTF-8 without the C library.
        if utf8_width(name) >= 0 {
            let label = if shorten { utf8_prefix(name, 2) } else { name[..] };
            labels.push(Name { label, utf8_width(label) });
            continue;
        }
        var short: u8[>..] = [];
        if shorten && ncal_shorten(name, 2, short) {
            let columns = ncal_columns(short);
            labels.push(Name { short, if columns >= 0 { columns } else { short.len } });
        } else {
            labels.push(Name { name, name_width(name) });
        }
    }
    return labels;
}

// Parses the full or abbreviated name of a month into 1 to 12, or returns 0.
fn parse_month_name(s: const u8[:]) -> i32 {
    if s.len == 0 { return 0; }
    for name, i in month_names() {
        let m = i as i32 + 1;
        if name.text == s { return m; }
        var plain: u8[>..] = [];
        ncal_strftime("%OB", 1900, m, 0, 0, plain);
        if plain == s { return m; }
    }
    return ncal_parse_month(s);
}
