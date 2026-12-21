#!/bin/bash

#SBATCH --job-name=cuda_test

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

conda activate llama

python llama/data_utils/cuda_test.py

date
