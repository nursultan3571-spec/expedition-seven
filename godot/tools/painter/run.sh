#!/bin/bash
# Рисует все картинки перевала в ./out (PAM). Нужны g++, python3, numpy, Pillow.
set -e; cd "$(dirname "$0")"; mkdir -p out
for f in mount ground props; do g++ -O3 -march=native -ffast-math -std=c++17 $f.cpp -o $f; done
./mount & ./props & ./ground & wait
