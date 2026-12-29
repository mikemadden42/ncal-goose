// Switches from the Julian to the Gregorian calendar.
//
// A reform is represented by the last day number in the Julian calendar.

import std;
import calendar;

// The calendar is Julian for all supported years.
let NEVER: i32 = 0x7fff_ffff;
// The switch in Great Britain and her colonies, always used by cal.
let BRITISH: i32 = julian_to_day(Date { 1752, 9, 2 });

// Converts a nominal date, including one in the gap of the reform.
fn date_to_day(reform: i32, date: Date) -> i32 {
    let nd = julian_to_day(date);
    return if nd <= reform { nd } else { gregorian_to_day(date) };
}

fn day_to_date(reform: i32, nd: i32) -> Date {
    if nd <= reform { day_to_julian(nd) } else { day_to_gregorian(nd) }
}

// Whether the date exists, that is, was not skipped by the reform.
fn date_exists(reform: i32, date: Date) -> bool {
    valid_fields(date) && date.y <= 99999 && day_to_date(reform, date_to_day(reform, date)) == date
}

// The first day that exists on or after the first of the month. The first of
// the month, or even the whole month, may have been skipped.
fn first_of_month(reform: i32, y: i32, m: i32) -> i32 {
    var nd = date_to_day(reform, Date { y, m, 1 });
    loop {
        let date = day_to_date(reform, nd);
        if (date.y == y && date.m >= m) || date.y > y { return nd; }
        nd++;
    }
}

// A country and the last day it used the Julian calendar.
struct Country {
    code:        const u8[:],   // mostly according to ISO 3166
    name:        const u8[:],
    last_julian: Date,
}

let COUNTRIES: Country[34] = [
    Country { "AL", "Albania", Date { 1912, 11, 30 } },
    Country { "AT", "Austria", Date { 1583, 10, 5 } },
    Country { "AU", "Australia", Date { 1752, 9, 2 } },
    Country { "BE", "Belgium", Date { 1582, 12, 14 } },
    Country { "BG", "Bulgaria", Date { 1916, 3, 31 } },
    Country { "CA", "Canada", Date { 1752, 9, 2 } },
    Country { "CH", "Switzerland", Date { 1655, 2, 28 } },
    Country { "CN", "China", Date { 1911, 12, 18 } },
    Country { "CZ", "Czech Republic", Date { 1584, 1, 6 } },
    Country { "DE", "Germany", Date { 1700, 2, 18 } },
    Country { "DK", "Denmark", Date { 1700, 2, 18 } },
    Country { "ES", "Spain", Date { 1582, 10, 4 } },
    Country { "FI", "Finland", Date { 1753, 2, 17 } },
    Country { "FR", "France", Date { 1582, 12, 9 } },
    Country { "GB", "United Kingdom", Date { 1752, 9, 2 } },
    Country { "GR", "Greece", Date { 1924, 3, 9 } },
    Country { "HU", "Hungary", Date { 1587, 10, 21 } },
    Country { "IS", "Iceland", Date { 1700, 11, 16 } },
    Country { "IT", "Italy", Date { 1582, 10, 4 } },
    Country { "JP", "Japan", Date { 1918, 12, 18 } },
    Country { "LT", "Lithuania", Date { 1918, 2, 1 } },
    Country { "LU", "Luxembourg", Date { 1582, 12, 14 } },
    Country { "LV", "Latvia", Date { 1918, 2, 1 } },
    Country { "NL", "Netherlands", Date { 1582, 12, 14 } },
    Country { "NO", "Norway", Date { 1700, 2, 18 } },
    Country { "PL", "Poland", Date { 1582, 10, 4 } },
    Country { "PT", "Portugal", Date { 1582, 10, 4 } },
    Country { "RO", "Romania", Date { 1919, 3, 31 } },
    Country { "RU", "Russia", Date { 1918, 1, 31 } },
    Country { "SI", "Slovenia", Date { 1919, 3, 4 } },
    Country { "SE", "Sweden", Date { 1753, 2, 17 } },
    Country { "TR", "Turkey", Date { 1926, 12, 18 } },
    Country { "US", "United States", Date { 1752, 9, 2 } },
    Country { "YU", "Yugoslavia", Date { 1919, 3, 4 } },
];

fn country_reform(country: i64) -> i32 { julian_to_day(COUNTRIES[country].last_julian) }

// The index of the country with exactly this code, or -1.
fn country_by_code(code: const u8[:]) -> i64 {
    for c, i in COUNTRIES { if c.code == code { return i; } }
    return -1;
}

// The index of the country of a locale name such as de_DE.UTF-8, or of the US.
fn country_by_locale(locale: const u8[:]) -> i64 {
    for c, i in COUNTRIES {
        let at = find(locale, c.code);
        if at > 0 && locale[at - 1] == '_' { return i; }
    }
    return country_by_code("US");
}
