#!/bin/bash

#SBATCH --job-name=ocr_images

#SBATCH --mail-user=rafe.lafrance@ufl.edu
#SBATCH --mail-type=ALL
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --output=/blue/guralnick/rafe.lafrance/LabelLlama/logs/%x_%j.out

#SBATCH --cpus-per-task=4
#SBATCH --mem=64gb
#SBATCH --time=00:01:00
#SBATCH --partition=hpg-rtx6000
#SBATCH --gres=gpu:1

echo "Starting vLLM server for OCR on $(hostname)"
echo "Job ID: $SLURM_JOB_ID"
echo "GPU: $CUDA_VISIBLE_DEVICES"

module purge
module load conda
module load cuda

conda activate llm-env

cd /blue/"$GROUP"/"$USER"/LabelLlama

export TRANSFORMERS_CACHE=/blue/"$GROUP"/"$USER"/LabelLlama/data/models
export HF_HOME=/blue/"$GROUP"/"$USER"/LabelLlama/data/models

source /home/$USER/hf

NODE_IP=$(hostname -i | awk '{print $1}')
echo "==================================================="
echo "Server will be at: http://${NODE_IP}:8000"
echo "Create SSH tunnel"
echo "ssh -L 8000:${NODE_IP}:8000 $USER@hgp.rc.ufl.edu"
echo "==================================================="

# Start vLLM server
vllm server \
    --model mistralai/Mixtral-8x7B-Instruct-v0.1 \
    --host 0.0.0.0 \
    --port 8000 \
    --tensor-parallel-size 1 \
    --dtype auto \
    --max-model-len 8192 \
    --gpu-memory-utilization 0.9 \
    --trust-remote-code

echo "Server done: $(date)"
