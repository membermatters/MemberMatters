# Local development helpers for RocMakers MemberMatters.
# Run `make` or `make help` to list targets.

SHELL := /bin/bash
.DEFAULT_GOAL := help

ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
BACKEND := $(ROOT)/memberportal
FRONTEND := $(ROOT)/src-frontend
VENV := $(BACKEND)/venv
REQUIREMENTS := $(BACKEND)/requirements.txt

# Django writes these relative to the backend working directory.
export MM_LOG_LOCATION ?= errors.log
export MM_DB_LOCATION ?= db.sqlite3

# Expanded at recipe runtime so `make setup` can create the venv first.
# Prefer a venv interpreter that already has Django 5. The default
# venv `python` can lag behind after a version upgrade.
FIND_PYTHON = \
	for candidate in \
		"$(VENV)/bin/python" \
		"$(VENV)/bin/python3" \
		"$(VENV)/bin/python3.15" \
		"$(VENV)/bin/python3.14" \
		"$(VENV)/bin/python3.13" \
		"$(VENV)/bin/python3.12" \
		"$(VENV)/bin/python3.11" \
		"$(VENV)/bin/python3.10"; do \
		if [ -x "$$candidate" ] && "$$candidate" -c "import django,sys; sys.exit(0 if django.VERSION[0] >= 5 else 1)" >/dev/null 2>&1; then \
			printf '%s\n' "$$candidate"; \
			break; \
		fi; \
	done

.PHONY: help setup dev start run backend frontend migrate

help:
	@echo "MemberMatters local development"
	@echo
	@echo "  make help      Show this list"
	@echo "  make setup     Install backend/frontend deps, migrate, load fixtures if needed"
	@echo "  make dev       Start Django (port 8000) and the Vue UI (port 8080)"
	@echo "  make backend   Start only the Django API"
	@echo "  make frontend  Start only the Vue UI"
	@echo "  make migrate   Apply Django migrations"
	@echo
	@echo "These targets also work from memberportal/ and src-frontend/."
	@echo "Open http://127.0.0.1:8080/ after make dev."

setup:
	@command -v python3 >/dev/null || { echo "python3 is required."; exit 1; }
	@command -v npm >/dev/null || { echo "npm is required."; exit 1; }
	@if [ ! -x "$(VENV)/bin/python" ]; then \
		echo "Creating virtualenv in memberportal/venv..."; \
		python3 -m venv "$(VENV)"; \
	fi
	@python="$$($(FIND_PYTHON))"; \
	if [ -z "$$python" ]; then \
		echo "Installing backend dependencies..."; \
		"$(VENV)/bin/python" -m pip install -r "$(REQUIREMENTS)"; \
		python="$$($(FIND_PYTHON))"; \
	fi; \
	if [ -z "$$python" ]; then \
		echo "Django 5 is not available in memberportal/venv after install."; \
		exit 1; \
	fi; \
	if [ ! -d "$(FRONTEND)/node_modules" ]; then \
		echo "Installing frontend dependencies..."; \
		( cd "$(FRONTEND)" && npm install ); \
	fi; \
	echo "Applying migrations..."; \
	( cd "$(BACKEND)" && "$$python" manage.py migrate ); \
	if ! ( cd "$(BACKEND)" && "$$python" manage.py shell -c "from profile.models import User; import sys; sys.exit(0 if User.objects.exists() else 1)" >/dev/null ); then \
		echo "Loading fixture user..."; \
		( cd "$(BACKEND)" && "$$python" manage.py loaddata fixtures/initial.json ); \
	fi

migrate:
	@python="$$($(FIND_PYTHON))"; \
	if [ -z "$$python" ]; then \
		echo "No virtualenv Python with Django 5 found. Run: make setup"; \
		exit 1; \
	fi; \
	cd "$(BACKEND)" && "$$python" manage.py migrate

backend:
	@python="$$($(FIND_PYTHON))"; \
	if [ -z "$$python" ]; then \
		echo "No virtualenv Python with Django 5 found. Run: make setup"; \
		exit 1; \
	fi; \
	cd "$(BACKEND)" && "$$python" manage.py runserver

frontend:
	@if [ ! -d "$(FRONTEND)/node_modules" ]; then \
		echo "Frontend dependencies are missing. Run: make setup"; \
		exit 1; \
	fi
	cd "$(FRONTEND)" && npm run dev

# Start both servers in one terminal. Ctrl+C stops both.
# Re-invoke make after setup so a newly created venv is picked up.
dev:
	@$(MAKE) --no-print-directory setup
	@python="$$($(FIND_PYTHON))"; \
	if [ -z "$$python" ]; then \
		echo "No virtualenv Python with Django 5 found."; \
		exit 1; \
	fi; \
	echo; \
	echo "Django API:  http://127.0.0.1:8000/"; \
	echo "Member UI:   http://127.0.0.1:8080/"; \
	echo "Press Ctrl+C to stop both servers."; \
	echo; \
	trap 'kill 0' EXIT INT TERM; \
	( cd "$(BACKEND)" && "$$python" manage.py runserver ) & \
	( cd "$(FRONTEND)" && npm run dev ) & \
	wait

start: dev
run: dev
