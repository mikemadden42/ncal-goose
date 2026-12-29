// Tests of the date arithmetic and text widths, which need no C:
//     goose run --debug unit_tests.goose

import std;
import calendar;
import easter;
import reform;
import width;

fn round_trips() {
    for nd: i32 in 0..julian_to_day(Date { 10000, 1, 1 }) {
        assert(julian_to_day(day_to_julian(nd)) == nd);
        assert(gregorian_to_day(day_to_gregorian(nd)) == nd);
    }
    let last = gregorian_to_day(Date { 1582, 10, 4 });
    assert(day_to_gregorian(last + 1) == Date { 1582, 10, 15 });
    assert(day_to_julian(last + 1) == Date { 1582, 10, 5 });
}

fn date_checks() {
    assert(!valid_fields(Date { 2024, 13, 1 }));
    assert(!valid_fields(Date { 2024, 0, 1 }));
    assert(!valid_fields(Date { 2023, 2, 29 }));
    assert(!valid_fields(Date { -1, 1, 1 }));
    assert(!valid_fields(Date { 100001, 1, 1 }));
    assert(!date_exists(BRITISH, Date { 1752, 9, 10 }));
    assert(!date_exists(BRITISH, Date { 1900, 2, 29 }));
    assert(!date_exists(BRITISH, Date { 100000, 1, 1 }));
    assert(date_exists(BRITISH, Date { 1700, 2, 29 }));
    assert(date_exists(NEVER, Date { 1900, 2, 29 }));
}

fn iso_weeks() {
    // One full Gregorian leap-year cycle.
    for year: i32 in 2000..2400 {
        let january = gregorian_to_day(Date { year, 1, 1 });
        for nd in january - 7..january + 8 {
            let thursday = nd + 3 - weekday(nd);
            let first = gregorian_to_day(Date { day_to_gregorian(thursday).y, 1, 1 });
            assert(week(nd) == 1 + (thursday - first) / 7);
        }
    }
}

fn easters() {
    assert(western_easter(2000) == Date { 2000, 4, 23 });
    assert(western_easter(2024) == Date { 2024, 3, 31 });
    assert(day_to_gregorian(orthodox_easter(2024)) == Date { 2024, 5, 5 });
    assert(day_to_julian(orthodox_easter(2024)) == Date { 2024, 4, 22 });
    for y: i32 in 1..10000 {
        assert(weekday(orthodox_easter(y)) == 6);
        if y >= 1583 {
            let date = western_easter(y);
            assert(weekday(gregorian_to_day(date)) == 6);
            assert((date.m == 3 && date.d >= 22) || (date.m == 4 && date.d <= 25));
        }
    }
}

fn reforms() {
    for c, i in COUNTRIES {
        let reform = country_reform(i);
        for nd in reform - 400..reform + 401 {
            let date = day_to_date(reform, nd);
            assert(date_exists(reform, date) && date_to_day(reform, date) == nd);
            let first = first_of_month(reform, date.y, date.m);
            assert(first <= nd);
            assert(day_to_date(reform, first).m == date.m);
            assert(day_to_date(reform, first - 1).m != date.m);
        }
    }
    // The day after 9999-05-31 (Julian) is in August (Gregorian).
    let late = julian_to_day(Date { 9999, 5, 31 });
    assert(first_of_month(late, 9999, 6) == late + 1);
    assert(first_of_month(late, 9999, 8) == late + 1);
}

fn locales() {
    fn code(locale: const u8[:]) -> const u8[:] { COUNTRIES[country_by_locale(locale)].code }
    assert(code("de_DE.UTF-8") == "DE");
    assert(code("sv_SE.UTF-8") == "SE");
    assert(code("C") == "US");
    assert(code("pt_BR.US-ASCII") == "US");
    assert(code("DE") == "US");
}

fn widths() {
    assert(utf8_width("") == 0);
    assert(utf8_width("May") == 3);
    assert(utf8_width("März") == 4);
    assert(utf8_width("12月") == 4);
    assert(utf8_width("e\xcc\x81") == 1);       // combining accent
    assert(utf8_width("الأحد") == 4);            // lam and alef join
    assert(utf8_width("វិច្ឆិកា") == 4);          // subscript consonant
    for bad in ["\xff", "\xc3", "\xc0\x80", "\xed\xa0\x80", "\xf4\x90\x80\x80", "a\x80"] {
        assert(utf8_width(bad) == -1);
    }
    assert(utf8_prefix("Monday", 2) == "Mo");
    assert(utf8_prefix("月曜日", 2) == "月");
    assert(utf8_prefix("e\xcc\x81e\xcc\x81e", 2) == "e\xcc\x81e\xcc\x81");
}

fn main() {
    round_trips();
    date_checks();
    iso_weeks();
    easters();
    reforms();
    locales();
    widths();
    print("unit tests passed");
}
