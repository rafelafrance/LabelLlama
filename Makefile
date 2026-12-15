.PHONY: test clean nvidia rocm hipergator hipergator_once
.ONESHELL:

test:
	uv run -m unittest discover

nvidia:
	uv venv
	source .venv/bin/activate
	uv sync
	uv add torch torchvision
	uv add vllm

rocm:
	uv venv
	source .venv/bin/activate
	uv sync
	uv pip install torch torchvision --index-url https://download.pytorch.org/whl/rocm7.14

hipergator:
	uv venv
	source .venv/bin/activate
	uv add torch torchvision transformers
	uv add llvm

hipergator_once:
	mv ~/.cache /blue/guralnick/rafe.lafrance/.cache
	ln -s /blue/guralnick/rafe.lafrance/.cache ~/.cache

clean:
	rm -rf .venv
	rm -rf build
	find -iname "*.pyc" -delete
