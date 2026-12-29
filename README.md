# ncal-goose

Display a calendar and the date of Easter: the BSD `cal(1)` and `ncal(1)`.

```
$ ncal -w 9 1752
    September 1752
Mo    18 25
Tu  1 19 26
We  2 20 27
Th 14 21 28
Fr 15 22 29
Sa 16 23 30
Su 17 24
      38 39
```

[Goose](https://aardappel.github.io/goose/) port of the Rust
[`ncal`](https://github.com/mikemadden42/ncal), itself a port of the C sources
in macOS 26 (`misc_cmds-45`), which come from FreeBSD. It behaves exactly like
the Rust port, whose README lists the deliberate differences from the original.
See `man/ncal.1` for the options. Unix only.

## Build and test

```sh
make                             # builds ncal, and cal as a link to it
make test                        # unit tests, and tests/run_tests.sh
make compare REF=some/directory  # against another ncal and cal
goose run ncal.goose -- -3       # run without building
```

This needs ncurses, for highlighting. It is part of macOS; on Linux, install its
development package (such as `libncurses-dev`).

There is a single program, which behaves like `cal` if its name starts with
that. To install it, copy or link it under both names.

## Layout

| File             | Contents                                            |
| ---------------- | --------------------------------------------------- |
| `ncal.goose`     | command line                                        |
| `calendar.goose` | dates, day numbers, weekdays and weeks              |
| `easter.goose`   | dates of Easter                                     |
| `reform.goose`   | switches from the Julian to the Gregorian calendar  |
| `render.goose`   | layout of months and years                          |
| `names.goose`    | names of months and weekdays in the user's locale   |
| `width.goose`    | terminal width of UTF-8 text                        |
| `system.goose`   | declarations for `ncal_sys.c`, and output           |
| `ncal_sys.c`     | the C library calls that Goose's modules don't offer |

Goose has no locales, wide characters, `strftime`, or terminal database, so
these come from C. `ncal.build` compiles that part into the program.

## License

MIT for the port (`LICENSE`); the original's BSD license (`LICENSE-BSD`)
applies as well.
