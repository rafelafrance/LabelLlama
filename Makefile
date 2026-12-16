.PHONY: test clean nvidia rocm hipergator hipergator_once
.ONESHELL:

test:
	uv run -m unittest discover

nvidia:
	uv venv
	source .venv/bin/activate
	uv sync
	uv pip install torch torchvision
	uv pip install vllm --torch-backend=auto
	vllm download-kernels

rocm:
	uv venv
	source .venv/bin/activate
	uv sync
	uv pip install torch torchvision --index-url https://download.pytorch.org/whl/rocm10.0
	uv pip install vllm --extra-index-url https://wheels.vllm.ai/rocm/

hipergator:
	uv venv
	source .venv/bin/activate
	uv pip install torch torchvision
	uv pip install llvm

hipergator_once:
	mv ~/.cache /blue/guralnick/rafe.lafrance/.cache
	ln -s /blue/guralnick/rafe.lafrance/.cache ~/.cache

clean:
	rm -rf .venv
	rm -rf build
	find -iname "*.pyc" -delete
