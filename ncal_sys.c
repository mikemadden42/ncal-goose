/* The C library calls ncal needs and Goose's modules do not offer: locales,
   wide characters, dates, the terminal database, and stdout writes whose
   errors are reported. Text stays raw bytes in the locale's encoding. */

#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include "goose.h"

#include <errno.h>
#include <langinfo.h>
#include <locale.h>
#include <signal.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <wchar.h>
#include <wctype.h>

/* From ncurses, whose headers define too many other names. */
int tgetent(char *, const char *);
char *tgetstr(const char *, char **);

/* A const u8[:] as an extern fn passes it. */
typedef struct { const uint8_t *data; int64_t len; } bytes;

/* The Goose struct Date. */
typedef struct { int32_t y, m, d; } date;

static void append(gs_rref out, const char *s) {
    gs_bld_append(out, s, (int64_t)strlen(s));
}

/* A NUL-terminated copy of a Goose byte slice. */
static char *copy_string(bytes s) {
    char *p = malloc((size_t)s.len + 1);
    if (!p) abort();
    if (s.len > 0) memcpy(p, s.data, (size_t)s.len);
    p[s.len] = '\0';
    return p;
}

/* The wide characters of a slice, NUL-terminated, or NULL if it is not valid
   in the locale's encoding. */
static wchar_t *widen(bytes s, size_t *len) {
    char *p = copy_string(s);
    /* There are never more characters than bytes. */
    wchar_t *wide = calloc((size_t)s.len + 1, sizeof *wide);
    if (!wide) abort();
    *len = mbstowcs(wide, p, (size_t)s.len + 1);
    free(p);
    if (*len != (size_t)-1) return wide;
    free(wide);
    return NULL;
}

/* Appends wide characters in the locale's encoding, if they have one. */
static bool append_wide(gs_rref out, const wchar_t *wide, size_t len) {
    size_t size = (len + 1) * MB_CUR_MAX;
    char *p = malloc(size);
    if (!p) abort();
    size_t n = wcstombs(p, wide, size);
    if (n != (size_t)-1) gs_bld_append(out, p, (int64_t)n);
    free(p);
    return n != (size_t)-1;
}

/* Adopts the locale of the environment. Returns 0, or errno if that failed and
   the "C" locale stays in effect. A write to a closed pipe then fails with
   EPIPE rather than killing the process. */
int32_t ncal_init(void) {
    signal(SIGPIPE, SIG_IGN);
    if (setlocale(LC_ALL, "")) return 0;
    return errno ? errno : EINVAL;
}

void ncal_strerror(int32_t code, gs_rref out) { append(out, strerror(code)); }

/* Appends the name of the locale used for dates. */
void ncal_time_locale(gs_rref out) {
    const char *name = setlocale(LC_TIME, NULL);
    append(out, name ? name : "C");
}

/* Appends strftime(3) of a date and weekday (from 0, Sunday). */
void ncal_strftime(bytes spec, int32_t y, int32_t m, int32_t d, int32_t wday,
                   gs_rref out) {
    struct tm tm;
    memset(&tm, 0, sizeof tm);
    tm.tm_year = y - 1900;
    tm.tm_mon = m - 1;
    tm.tm_mday = d;
    tm.tm_wday = wday;
    char buf[256];
    char *format = copy_string(spec);
    size_t n = strftime(buf, sizeof buf, format, &tm);
    free(format);
    gs_bld_append(out, buf, (int64_t)n);
}

/* Whether the locale puts the day before the month. */
bool ncal_day_first(void) {
#ifdef D_MD_ORDER
    return *nl_langinfo(D_MD_ORDER) == 'd';
#else
    /* D_FMT describes the numeric date, including year-first formats. */
    for (const char *p = nl_langinfo(D_FMT); (p = strchr(p, '%')); p++) {
        char c = p[1] == 'O' ? p[2] : p[1];
        if (c && strchr("de", c)) return true;
        if (c && strchr("mbBhDF", c)) return false;
    }
    return false;
#endif
}

/* Parses a full or abbreviated month name into 1 to 12, or returns 0. */
int32_t ncal_parse_month(bytes name) {
    static const char *const formats[] = {"%B", "%b"};
    char *s = copy_string(name);
    int32_t m = 0;
    for (int i = 0; i < 2 && !m; i++) {
        struct tm tm;
        memset(&tm, 0, sizeof tm);
        const char *end = strptime(s, formats[i], &tm);
        if (end && !*end) m = tm.tm_mon + 1;
    }
    free(s);
    return m;
}

/* Appends the text with its first character in upper case. Returns false if
   the text is not valid in the locale's encoding. */
bool ncal_capitalize(bytes name, gs_rref out) {
    size_t len;
    wchar_t *wide = widen(name, &len);
    if (!wide) return false;
    wide[0] = (wchar_t)towupper((wint_t)wide[0]);
    bool ok = append_wide(out, wide, len);
    free(wide);
    return ok;
}

/* Appends the longest prefix of the text that fits in the given columns.
   Returns false if the text is not valid in the locale's encoding. */
bool ncal_shorten(bytes name, int32_t columns, gs_rref out) {
    size_t len;
    wchar_t *wide = widen(name, &len);
    if (!wide) return false;
    while (wcswidth(wide, len) > columns) wide[--len] = L'\0';
    bool ok = append_wide(out, wide, len);
    free(wide);
    return ok;
}

/* The width of the text, or -1 if it is not valid in the locale's encoding or
   has unprintable characters. */
int32_t ncal_columns(bytes text) {
    size_t len;
    wchar_t *wide = widen(text, &len);
    if (!wide) return -1;
    int32_t width = wcswidth(wide, len);
    free(wide);
    return width;
}

/* The current local date. */
void ncal_today(date *d) {
    time_t now = time(NULL);
    struct tm tm;
    memset(&tm, 0, sizeof tm);
    localtime_r(&now, &tm);
    d->y = tm.tm_year + 1900;
    d->m = tm.tm_mon + 1;
    d->d = tm.tm_mday;
}

bool ncal_is_terminal(void) { return isatty(STDOUT_FILENO); }

/* Appends the terminal's sequences to turn highlighting on and off. Returns
   false if it has none. */
bool ncal_standout(gs_rref on, gs_rref off) {
    /* ncurses ignores the buffer, and reads TERM for a null name. */
    if (tgetent(NULL, NULL) != 1) return false;
    const char *so = tgetstr("so", NULL);
    if (!so) return false;
    append(on, so);
    const char *se = tgetstr("se", NULL);
    if (!se) return false;
    append(off, se);
    return true;
}

/* Writes all of data to stdout. Returns 0, -1 for a closed pipe, or errno. */
int32_t ncal_write(bytes data) {
    const uint8_t *p = data.data;
    int64_t left = data.len;
    while (left > 0) {
        ssize_t n = write(STDOUT_FILENO, p, (size_t)left);
        if (n < 0) {
            if (errno == EINTR) continue;
            return errno == EPIPE ? -1 : errno;
        }
        p += n;
        left -= n;
    }
    return 0;
}
