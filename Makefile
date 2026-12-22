.PHONY: test clean nvidia rocm hipergator hipergator_once
.ONESHELL:

test:
	uv run -m unittest discover

nvidia:
	uv venv
	source .venv/bin/activate
	uv sync
	uv pip install torch torchvision
	# uv pip install vllm
	# vllm download-kernels

rocm:
	uv venv
	source .venv/bin/activate
	uv sync
	uv pip install torch torchvision --index-url https://download.pytorch.org/whl/rocm10.0

hipergator:
	export TRANSFORMERS_CACHE=/blue/"$GROUP"/"$USER"/models
	export HF_HOME=/blue/"$GROUP"/"$USER"/models
	module load conda cuda
	conda create -n llm-env python=3.10
	conda activate llm-env
	source /home/$USER/hf
	pip install vllm
	conda install --file requirements.txt

hipergator_once:
	mv ~/.cache /blue/guralnick/rafe.lafrance/.cache
	ln -s /blue/guralnick/rafe.lafrance/.cache ~/.cache

clean:
	rm -rfv .venv
	rm -rfv build
	find -iname "*.pyc" -delete
