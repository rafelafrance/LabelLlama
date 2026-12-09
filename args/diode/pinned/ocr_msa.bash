#!/bin/bash

stamp=$(date +%y%m%d)

data_dir=data/diode/msa/pinned_label_samples
  
uv run ./llama/ocr_images.py \
  --api-host http://localhost:9931/v1 \
  --image-glob "$data_dir"/"*.JPG" \
  --ocr-file "$data_dir"/ocr_msa_"$stamp".csv \
  --model-id gemma-4-E4B-it-GGUF \
  --max-tokens 2048 \
  --prompt-md prompts/ocr_v2.md \
  --threads 4 \
  --timeout 180

uv run ./llama/msa/group_ocr_results.py \
    --in-csv "$data_dir"/ocr_msa_"$stamp".csv \
    --out-csv "$data_dir"/ocr_msa_"$stamp"_grouped.csv \
    --pattern '(SSP_)\d+(\w)'

uv run ./llama/msa/msa_ocr_results.py \
    --ocr-file "$data_dir"/ocr_msa_"$stamp"_grouped.csv \
    --consensus-file "$data_dir"/ocr_msa_"$stamp"_aligned.csv

