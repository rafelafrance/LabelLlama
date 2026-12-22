#!/bin/bash

#SBATCH --job-name=ocr_images_fsca_001

#SBATCH --mail-user=rafe.lafrance@ufl.edu
#SBATCH --mail-type=ALL
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --output=/blue/guralnick/rafe.lafrance/LabelLlama/logs/%x_%j.out

#SBATCH --cpus-per-task=4
#SBATCH --mem=64gb
#SBATCH --time=08:00:00

date
hostname
pwd

module purge
module load conda cuda
cd /blue/"$GROUP"/"$USER"/LabelLlama

conda activate llm-env

export NODE=172.16.134.155
ssh -L 8000:"$NODE":8000 "$USER"@hpg.rc.ufl.edu

uv run /blue/"$GROUP"/"$USER"/LabelLlama/llama/ocr_images.py \
  --image-glob /blue/"$GROUP"/share/diode/fsca_001/'**/*' \
  --ocr-file /blue/"$GROUP"/"$USER"/LabelLlama/data/diode/ocr_images_fsca_001.csv \
  --model-id Qwen/Qwen3-VL-32B-Instruct \
  --max-tokens 2048 \
  --prompt-md prompts/ocr_v2.md \
  --threads 4 \
  --api-host http://localhost:8000/v1

date
