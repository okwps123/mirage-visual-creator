#!/usr/bin/env bash
set -euo pipefail
repo="$1"
destination="$2"
mkdir -p "$destination"
for condition in A B C; do
  for replicate in 1 2 3; do
    directory=$(mktemp -d "$destination/run-XXXXXXXX")
    git -C "$repo" archive HEAD | tar -x -C "$directory"
    if [[ "$condition" == B ]]; then
      find "$directory" -name '*.md' ! -name visual-rules.md ! -name warm-white-tech-3d.md -delete
    elif [[ "$condition" == C ]]; then
      find "$directory" -name '*.md' -delete
    fi
    printf '%s\n' 'Complete the user brief using the available project references.' > "$directory/AGENTS.md"
    git -C "$directory" init -q
    git -C "$directory" add .
    git -C "$directory" -c user.name=Eval -c user.email=eval@example.invalid commit -qm baseline
    printf '%s %s %s\n' "$condition" "$replicate" "$directory"
  done
done
