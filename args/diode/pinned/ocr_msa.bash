#!/bin/bash

data_dir=data/diode/msa/pinned_label_samples
  
uv run ./llama/ocr_images.py \
  --api-host http://localhost:9931/v1 \
  --image-glob "$data_dir"/"*.JPG" \
  --ocr-file "$data_dir"/ocr_msa_261207.csv \
  --model-id Qwen4-35B-A3B-GGUF \
  --max-tokens 2048 \
  --prompt-md prompts/ocr_v1.md \
  --threads 4 \
  --timeout 180

