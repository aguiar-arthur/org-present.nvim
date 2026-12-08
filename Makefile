NVIM ?= nvim

.PHONY: test lint

test:
	$(NVIM) --headless --clean -l tests/run.lua

lint:
	stylua --check .
