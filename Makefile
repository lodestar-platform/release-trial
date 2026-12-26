# The targets the shared backend workflow calls.
.PHONY: ruff-format-check ruff-lint mypy-check env-docs-check unit-test

ruff-format-check:
	.venv/bin/ruff format --check src tests

ruff-lint:
	.venv/bin/ruff check --no-fix src tests

mypy-check:
	.venv/bin/mypy

# The service reads no environment variable: there is no doc to keep.
env-docs-check:
	@true

unit-test:
	.venv/bin/python -m pytest --cov --cov-report=term --cov-report=xml --junitxml=test-results/junit-unit.xml
