# Tactician: three compilers (C, C++, Java style) on one shared core.
#
#   make            build build/tactician-c, tactician-cpp, tactician-java
#   make test       build everything and run the whole test suite
#   make clean      remove build/
#
# The core (AST, symbol table, semantic analysis, TAC) and the shared
# front-end helpers are compiled once. Each language then gets its own
# Flex lexer and Bison parser, and the three are linked separately, so the
# generated yylex/yyparse names never clash.

# make's built-in default for CC is "cc", which MinGW does not provide.
ifeq ($(origin CC),default)
CC := gcc
endif
FLEX   ?= flex
BISON  ?= bison
CFLAGS ?= -std=c99 -Wall -Wextra -pedantic -O1

ifeq ($(OS),Windows_NT)
EXE := .exe
else
EXE :=
endif

BUILD     := build
LANGUAGES := c cpp java

CORE_SOURCES := src/core/ast/ast.c \
                src/core/symbol_table/symbol_table.c \
                src/core/semantic/semantic.c \
                src/core/tac/tac.c \
                src/core/interpreter/interpreter.c
SHARED_SOURCES := src/frontend/token.c src/frontend/lexer_support.c

CORE_HEADERS := $(wildcard src/core/*/*.h) $(wildcard src/frontend/*.h)

CORE_OBJECTS   := $(patsubst src/%.c,$(BUILD)/obj/%.o,$(CORE_SOURCES) $(SHARED_SOURCES))
DRIVER_OBJECT  := $(BUILD)/obj/main.o

COMPILERS := $(foreach lang,$(LANGUAGES),$(BUILD)/tactician-$(lang)$(EXE))

.PHONY: all test test-unit clean $(LANGUAGES)

all: $(COMPILERS)

c: $(BUILD)/tactician-c$(EXE)
cpp: $(BUILD)/tactician-cpp$(EXE)
java: $(BUILD)/tactician-java$(EXE)

# ---- shared core and driver: compiled once ---------------------------------

$(BUILD)/obj/%.o: src/%.c $(CORE_HEADERS)
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -Isrc/frontend -c -o $@ $<

# ---- one front end per language -------------------------------------------
# $(1) is the language folder name (c, cpp, java).

define FRONT_END
$(BUILD)/$(1)/parser.tab.c $(BUILD)/$(1)/parser.tab.h: src/lang/$(1)/parser.y
	@mkdir -p $(BUILD)/$(1)
	$(BISON) -d -o $(BUILD)/$(1)/parser.tab.c $$<

$(BUILD)/$(1)/lexer.c: src/lang/$(1)/lexer.l
	@mkdir -p $(BUILD)/$(1)
	$(FLEX) -o $$@ $$<

$(BUILD)/$(1)/parser.o: $(BUILD)/$(1)/parser.tab.c $(CORE_HEADERS)
	$(CC) $(CFLAGS) -Isrc/frontend -Isrc/core/ast -I$(BUILD)/$(1) -c -o $$@ $$<

# Flex output is not -pedantic clean, so it gets the default warnings only.
$(BUILD)/$(1)/lexer.o: $(BUILD)/$(1)/lexer.c $(CORE_HEADERS)
	$(CC) -std=c99 -O1 -Isrc/frontend -c -o $$@ $$<

$(BUILD)/$(1)/lexer_adapter.o: src/frontend/lexer_adapter.c $(BUILD)/$(1)/parser.tab.h $(CORE_HEADERS)
	$(CC) $(CFLAGS) -Isrc/frontend -Isrc/core/ast -I$(BUILD)/$(1) -c -o $$@ $$<

$(1)_FRONT_END := $(BUILD)/$(1)/parser.o $(BUILD)/$(1)/lexer.o $(BUILD)/$(1)/lexer_adapter.o

$(BUILD)/tactician-$(1)$(EXE): $(DRIVER_OBJECT) $(CORE_OBJECTS) $$($(1)_FRONT_END)
	$(CC) $(CFLAGS) -o $$@ $$^
endef

$(foreach lang,$(LANGUAGES),$(eval $(call FRONT_END,$(lang))))

# ---- tests ------------------------------------------------------------------

UNIT_TESTS := $(BUILD)/symbol-table-tests$(EXE) $(BUILD)/tac-tests$(EXE)

$(BUILD)/symbol-table-tests$(EXE): tests/unit/symbol_table_unit.c $(CORE_OBJECTS) $(c_FRONT_END)
	$(CC) $(CFLAGS) -o $@ $^

$(BUILD)/tac-tests$(EXE): tests/unit/tac_unit.c $(CORE_OBJECTS) $(c_FRONT_END)
	$(CC) $(CFLAGS) -o $@ $^

test-unit: $(UNIT_TESTS)
	$(BUILD)/symbol-table-tests$(EXE) tests/plain/symbol_table/nested_scopes.tac
	$(BUILD)/tac-tests$(EXE)

test: all test-unit
	sh tests/run_tests.sh

clean:
	rm -rf $(BUILD)
