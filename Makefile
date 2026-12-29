.PHONY: all test compare fmt fmt-check clean

SOURCES = ncal.goose calendar.goose easter.goose names.goose reform.goose \
	render.goose system.goose width.goose

all: ncal cal

ncal: $(SOURCES) ncal_sys.c ncal.build
	goose build ncal.goose

# The program behaves like cal if its name starts with that.
cal: ncal
	ln -sf ncal cal

test: all
	goose run --debug unit_tests.goose
	sh tests/run_tests.sh .

# make compare REF=directory with other ncal and cal
compare: all
	sh tests/compare.sh $(REF)

fmt:
	goose format $(SOURCES) unit_tests.goose

fmt-check:
	goose format --check $(SOURCES) unit_tests.goose

clean:
	rm -f ncal cal
