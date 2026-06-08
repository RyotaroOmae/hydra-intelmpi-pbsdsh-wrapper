#!/bin/sh

#PBS -q tqueue
#PBS -N pbsdsh-test
#PBS -oe
#PBS -l nodes=4:ppn=1
#PBS -n

EXEDIR=.
LOGDIR=log

cd ~/hydra-wrap/

export PATH="$HOME/hydra-wrap/bin:$PATH"
export I_MPI_HYDRA_BOOTSTRAP=pbsdsh
export I_MPI_HYDRA_BOOTSTRAP_EXEC="$HOME/hydra-wrap/bin/pbsdsh"

echo "PATH=$PATH" >> log.txt
echo "which pbsdsh=$(which pbsdsh)" >> log.txt
echo "I_MPI_HYDRA_BOOTSTRAP=$I_MPI_HYDRA_BOOTSTRAP" >> log.txt


