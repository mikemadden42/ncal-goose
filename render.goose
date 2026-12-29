// Layout of consecutive months.

import std;
import calendar;
import reform;
import system;
import names;

struct Style {
    cal:         bool,          // one line per week as cal, not per weekday as ncal
    reform:      i32,
    day_of_year: bool,          // number days from January 1st
    weeks:       bool,          // show week numbers (ncal only)
    highlight:   i32,           // the day number to highlight, or no_day
    standout:    bool,          // highlight with on and off rather than by overstriking
    on:          const u8[:],
    off:         const u8[:],
}

let no_day: i32 = -1000;

// The days of a month as day numbers, first..end.
struct Month { jan1: i32, first: i32, end: i32 }

// Months are identified by their number since January of year zero.
fn month_index(y: i32, m: i32) -> i32 { y * 12 + m - 1 }
fn index_year(index: i32) -> i32 { index / 12 }
fn index_month(index: i32) -> i32 { index % 12 + 1 }

fn make_month(style: Style&, index: i32) -> Month {
    fn start(i: i32) -> i32 { first_of_month(style.reform, index_year(i), index_month(i)) }
    return Month { jan1: start(index - index % 12), first: start(index), end: start(index + 1) };
}

fn blanks(out: u8[>..]&, n: i64) { for i in n { out.push(' '); } }

// Appends a line's text padded to the width of its column.
fn fill_to(out: u8[>..]&, used: i64, width: i64) { blanks(out, width - used); }

// Width of a day, including at least one leading blank.
fn cell_width(style: Style&) -> i64 { if style.day_of_year { 4 } else { 3 } }

// Appends one day, or blanks if it is before the month, without the leading
// blank that separates it from the previous one.
fn put_day(out: u8[>..]&, style: Style&, month: Month, nd: i32) {
    let width = cell_width(style) - 1;
    if nd < month.first { blanks(out, width); return; }
    let n = if style.day_of_year { nd - month.jan1 + 1 } else { day_to_date(style.reform, nd).d };
    if nd != style.highlight { format_int(out, n, 10, width); return; }

    var text: u8[..8] = [];
    format_int(text, n, 10, width);
    if style.standout {
        format(out, style.on, text, style.off);
    } else {
        for c in text { out.append("_\x08"); out.push(c); }
    }
}

// Appends the days of a weekday, from 0 (Monday), for ncal. Returns the width.
fn put_weekday_line(out: u8[>..]&, style: Style&, month: Month, wd: i32) -> i64 {
    var width = 0;
    var nd = month.first - weekday(month.first) + wd;
    while nd < month.end {
        out.push(' ');
        put_day(out, style, month, nd);
        width += cell_width(style);
        nd += 7;
    }
    return width;
}

// Appends the week numbers for ncal, blank for Julian weeks. Returns the width.
fn put_week_numbers(out: u8[>..]&, style: Style&, month: Month) -> i64 {
    var width = 0;
    var monday = month.first - weekday(month.first);
    while monday < month.end {
        if monday <= style.reform { blanks(out, cell_width(style)); }
        else { format_int(out, week(monday), 10, cell_width(style)); }
        width += cell_width(style);
        monday += 7;
    }
    return width;
}

// Appends the days of a week, counted from 0, for cal, each in a cell with
// extra blanks. Returns the width.
fn put_week_line(out: u8[>..]&, style: Style&, month: Month, i: i32, extra: i64) -> i64 {
    var width = 0;
    let sunday = month.first - (weekday(month.first) + 1) % 7 + 7 * i;
    for nd in sunday..min(month.end, sunday + 7) {
        // The first column has no separating blank.
        let gap = if nd == sunday { extra } else { extra + 1 };
        blanks(out, gap);
        put_day(out, style, month, nd);
        width += gap + cell_width(style) - 1;
    }
    return width;
}

// Appends the names of the weekdays for cal, from Sunday. Returns the width.
fn put_header(out: u8[>..]&, style: Style&, weekdays: const Name[:]) -> i64 {
    var width = 0;
    for i in 7 {
        let name .= weekdays[(i + 6) % 7];
        let gap = max(cell_width(style), name.width + 1) - name.width - (if i == 0 { 1 } else { 0 });
        blanks(out, gap);
        out.append(name.text);
        width += gap + name.width;
    }
    return width;
}

// Appends the months from first to last, inclusive, writing out the buffer
// whenever it gets large.
fn put_months(out: u8[>..]&, style: Style&, first: i32, last: i32) {
    let months = month_names();
    let weekdays = weekday_names();
    let label_width = weekdays[0].width;
    let extra = max(label_width + 1 - cell_width(style), 0);

    // Seven days, the first one without a leading blank, or up to six weeks.
    let month_width = if style.cal { 7 * (cell_width(style) + extra) - 1 } else { 6 * cell_width(style) };
    let per_row: i32 = if style.cal { if style.day_of_year { 2 } else { 3 } }
                       else { if style.day_of_year { 3 } else { 4 } };
    let gap = if style.cal { 2 } else { 0 };

    // With at least one full row, starting where a row would start in a whole
    // year, years are shown above the months. Otherwise they follow each name.
    let year_above = last - first + 1 >= per_row && first % 12 % per_row == 0;
    var year_shown: i32 = -1;

    var start = first;
    while start <= last {
        let end = min(start + per_row, last + 1);

        // Long titles widen the columns.
        fn title_width(index: i32) -> i64 {
            let name_width = months[index % 12].width;
            return if year_above { name_width } else { name_width + 1 + str(index_year(index)).len };
        }
        let title_gap = if !style.cal && end - start > 1 { 1 } else { 0 };
        var width = month_width;
        for i in start..end { width = max(width, title_width(i) + title_gap); }

        if start != first { out.push('\n'); }
        let year = index_year(start);
        if year_above && year != year_shown {
            let text = str(year);
            blanks(out, (per_row * width - text.len) / 2);
            format(out, text, "\n");
            year_shown = year;
        }

        if !style.cal { blanks(out, label_width + 2); }
        for i in start..end {
            let used = title_width(i);
            let leading = if style.cal { (width - used) / 2 } else { 0 };
            blanks(out, leading);
            out.append(months[i % 12].text);
            if !year_above { format(out, " ", index_year(i)); }
            fill_to(out, leading + used, width + gap);
        }
        out.push('\n');

        var row: Month[..4] = [];
        for i in start..end { row.push(make_month(style, i)); }
        if style.cal {
            for month in row { fill_to(out, put_header(out, style, weekdays), width + gap); }
            out.push('\n');
            for i: i32 in 0..6 {
                for month in row { fill_to(out, put_week_line(out, style, month, i, extra), width + gap); }
                out.push('\n');
            }
        } else {
            for name, wd in weekdays {
                out.append(name.text);
                for month in row { fill_to(out, put_weekday_line(out, style, month, wd as i32), width); }
                out.push('\n');
            }
            if style.weeks {
                blanks(out, label_width);
                for month in row { fill_to(out, put_week_numbers(out, style, month), width); }
                out.push('\n');
            }
        }
        if out.len > 65536 { flush(out); }
        start = end;
    }
}
