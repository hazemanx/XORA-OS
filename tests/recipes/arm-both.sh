#!/bin/bash
# The whole FL Studio test, then the sound comparison.
bash tests/recipes/fl-try.sh "$1"; A=$?; bash tests/recipes/arm-close.sh "$1"; exit $A
