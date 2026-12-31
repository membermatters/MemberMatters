# Forward local-dev targets to the repo-root Makefile.
ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
.DEFAULT_GOAL := help

.PHONY: help setup dev start run backend frontend migrate
help setup dev start run backend frontend migrate:
	@$(MAKE) -C "$(ROOT)" $@
