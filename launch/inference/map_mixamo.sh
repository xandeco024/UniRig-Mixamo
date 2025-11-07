#!/bin/bash
# Map ArticulationXL skeleton to Mixamo naming convention
input=""
output=""

while [[ "$#" -gt 0 ]]; do
    case $1 in
        --input) input="$2"; shift ;;
        --output) output="$2"; shift ;;
        *) echo "Unknown parameter: $1"; exit 1 ;;
    esac
    shift
done

# Run mapper with Blender Python
cmd=" \
    python -m src.inference.map_to_mixamo \
    --input=$input \
    --output=$output \
"

cmd="$cmd &"
eval $cmd

wait

echo "done"
