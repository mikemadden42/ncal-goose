// Dates of Easter Sunday.

import calendar;

// Easter Sunday of the western churches, in the Gregorian calendar, from 1583.
fn western_easter(y: i32) -> Date {
    assert(y >= 1583 && y <= 99999);
    let n = y % 19;
    let c = y / 100;
    let k = (c - 17) / 25;
    let e = (c - c / 4 - (c - k) / 3 + 19 * n + 15) % 30;
    let i = e - (e / 28) * (1 - (e / 28) * (29 / (e + 1)) * ((21 - n) / 11));
    let j = (y + y / 4 + i + 2 - c + c / 4) % 7;
    let l = i - j;
    let m = 3 + (l + 40) / 44;
    return Date { y, m, l + 28 - 31 * (m / 4) };
}

// Easter limits in the 19-year metonic cycle: 21 to 31 are in March, 1 to 18
// in April. Easter is the first Sunday after the limit.
const EASTER_LIMITS: i32[19] = [5, 25, 13, 2, 22, 10, 30, 18, 7, 27, 15, 4, 24, 12, 1, 21, 9, 29, 17];

// Day number of Easter Sunday of the orthodox churches.
fn orthodox_easter(y: i32) -> i32 {
    assert(y >= 0 && y <= 99999);
    let d = EASTER_LIMITS[y % 19];
    let limit = julian_to_day(Date { y, if d < 21 { 4 } else { 3 }, d });
    let wd = weekday(limit);
    return if wd == 6 { limit + 7 } else { limit + 6 - wd };
}
