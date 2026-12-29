// Conversion between dates and day numbers.
//
// A day number counts the days since March 1st of the year zero.

import std;

// A calendar date with one-based month and day.
struct Date { y: i32, m: i32, d: i32 }

// Internal representation: the year starts on March 1st, and months and days
// are zero-based. Leap days thus fall at the end of the year, so no separate
// month table is needed for leap years.
struct InternalDate { y: i32, m: i32, d: i32 }

// Days elapsed in an (internal) year before each month, March first.
const MONTH_START: i32[12] = [0, 31, 61, 92, 122, 153, 184, 214, 245, 275, 306, 337];
// The same for 1582, when ten days were dropped from October.
const MONTH_START_1582: i32[12] = [0, 31, 61, 92, 122, 153, 184, 214, 235, 265, 296, 327];

// October 4th 1582, the last Julian day in the original reform.
let LAST_JULIAN:     InternalDate = InternalDate { y: 1582, m: 7, d: 3 };
let LAST_JULIAN_DAY: i32          = julian_day(LAST_JULIAN);

// November 17th 1997, a Monday.
let SOME_MONDAY: i32 = gregorian_day(InternalDate { y: 1997, m: 8, d: 16 });

// Checks the year and the Julian month length. Gregorian leap rules and
// skipped dates are up to checked_day. Year 100000 is only for calculations
// past the last month that can be shown.
fn valid_fields(date: Date) -> bool {
    let days = match date.m {
        2 => if date.y % 4 == 0 { 29 } else { 28 },
        4, 6, 9, 11 => 30,
        1..13 => 31,
        _ => 0,
    };
    return date.y >= 0 && date.y <= 100000 && date.d >= 1 && date.d <= days;
}

fn to_internal(date: Date) -> InternalDate {
    assert(valid_fields(date));
    if date.m > 2 { InternalDate { date.y, date.m - 3, date.d - 1 } }
    else { InternalDate { date.y - 1, date.m + 9, date.d - 1 } }
}

fn from_internal(date: InternalDate) -> Date {
    if date.m < 10 { Date { date.y, date.m + 3, date.d + 1 } }
    else { Date { date.y + 1, date.m - 9, date.d + 1 } }
}

fn julian_day(date: InternalDate) -> i32 {
    date.d + MONTH_START[date.m] + date.y * 365 + div_euclid(date.y, 4)
}

fn gregorian_day(date: InternalDate) -> i32 {
    let nd = julian_day(date);
    if date.y >= 1600 {
        // Multiples of 100 that aren't multiples of 400 are not leap years.
        nd - 10 - (date.y - 1600) / 100 + (date.y - 1600) / 400
    } else if nd > LAST_JULIAN_DAY { nd - 10 }
    else { nd }
}

// Day number of a date in the Julian calendar.
fn julian_to_day(date: Date) -> i32 { julian_day(to_internal(date)) }

// Day number of a date in the Gregorian calendar. Dates up to 1582-10-04 are
// taken to be Julian.
fn gregorian_to_day(date: Date) -> i32 { gregorian_day(to_internal(date)) }

// Inverse of julian_to_day.
fn day_to_julian(nd: i32) -> Date {
    let y, rest = split_year(nd) { julian_day(it) };
    let m = month_at(rest, MONTH_START);
    return from_internal(InternalDate { y, m, rest - MONTH_START[m] });
}

// Inverse of gregorian_to_day.
fn day_to_gregorian(nd: i32) -> Date {
    let y, rest = split_year(nd) { gregorian_day(it) };
    let table: const i32[:] = if y == LAST_JULIAN.y { MONTH_START_1582 } else { MONTH_START };
    let m = month_at(rest, table);
    var d = rest - table[m];
    // Skip the ten days dropped from October 1582.
    if y == LAST_JULIAN.y && m == LAST_JULIAN.m && d > LAST_JULIAN.d { d += 10; }
    return from_internal(InternalDate { y, m, d });
}

// Finds the internal year containing nd, and the day's offset in that year,
// given the function that converts to a day number.
fn split_year<TO_DAY>(nd: i32) -> i32, i32 {
    assert(nd >= -60 && nd <= TO_DAY(InternalDate { 100000, 9, 30 }));
    // The estimate is never too small, so search downwards.
    var y = nd / 365;
    loop {
        let start = TO_DAY(InternalDate { y, 0, 0 });
        if start <= nd { return y, nd - start; }
        y--;
    }
}

// The zero-based month of a day offset in a year.
fn month_at(rest: i32, table: const i32[:]) -> i32 {
    var m: i32 = 11;
    while table[m] > rest { m--; }
    return m;
}

// Weekday of a day number, from 0 (Monday) to 6 (Sunday).
fn weekday(nd: i32) -> i32 { (nd - SOME_MONDAY) % 7 }

// Week number of a day (Gregorian calendar). Weeks start on Monday, and week
// 1 is the first with at least four days in the new year.
fn week(nd: i32) -> i32 {
    var y = day_to_gregorian(nd).y + 1;
    while nd < first_week(y) { y--; }
    return (nd - first_week(y)) / 7 + 1;
}

// The first day of week 1 of year y.
fn first_week(y: i32) -> i32 {
    let jan1 = gregorian_to_day(Date { y, 1, 1 });
    let wd = weekday(jan1);
    return if wd > 3 { jan1 - wd + 7 } else { jan1 - wd };
}
