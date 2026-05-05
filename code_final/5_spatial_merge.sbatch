#!/bin/bash
#SBATCH --nodes=1
#SBATCH --cpus-per-task=1
#SBATCH --time=48:00:00
#SBATCH --mem=64GB
#SBATCH --job-name=spatial_merge_5
#SBATCH --mail-type=END
#SBATCH --mail-user=rc5176@nyu.edu
#SBATCH --array=1-56
#SBATCH -o ./5_spatial_merge.out

module purge;
module load r/gcc/4.2.0;


export LUC_ROOT="${LUC_ROOT:-$(cd .. && pwd)/}"
INFILE="${LUC_ROOT}data/processed/grids/$SLURM_ARRAY_TASK_ID.csv"
if test -f "$INFILE"; then
  Rscript 5_spatial_merge.r $SLURM_ARRAY_TASK_ID
fi
