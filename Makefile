EMACS ?= emacs
DENOTE_DIR ?= $(HOME)/.config/emacs/straight/repos/denote
EMACS_BATCH = $(EMACS) -Q --batch -L "$(DENOTE_DIR)" -L .

.PHONY: check test compile check-deps

check:
	$(MAKE) test
	$(MAKE) compile

check-deps:
	@test -f "$(DENOTE_DIR)/denote.el" || { echo "Denote not found in $(DENOTE_DIR); set DENOTE_DIR=/path/to/denote" >&2; exit 1; }

test: check-deps
	$(EMACS_BATCH) -l denote-corfu.el -l test/denote-corfu-test.el -f ert-run-tests-batch-and-exit

compile: check-deps
	$(EMACS_BATCH) --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile denote-corfu.el
