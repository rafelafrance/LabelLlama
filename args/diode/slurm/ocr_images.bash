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
#SBATCH --partition=hpg-rtx6000
#SBATCH --gres=gpu:1

date
hostname
pwd

module purge
module load conda cuda
cd /blue/guralnick/rafe.lafrance/LabelLlama

source /home/rafe.lafrance/hf
source /blue/guralnick/rafe.lafrance/LabelLlama/.venv/bin/activate

export TRITON_DEFAULT_FP_FUSION=1

# export PATH=/blue/guralnick/rafe.lafrance/LabelLlama/.venv/bin:$PATH

uv run /blue/guralnick/rafe.lafrance/LabelLlama/llama/pipelines/ocr_images.py \
    --image-glob '/blue/guralnick/share/diode/fsca_001/**/*' \
    --ocr-file /blue/guralnick/rafe.lafrance/LabelLlama/data/diode/ocr_images_fsca_001.csv \
    --prompt-md prompts/ocr_v2.md \
    --model-id Qwen/Qwen3-VL-32B-Instruct \
    --max-tokens 2048 \
    --threads 4

date
