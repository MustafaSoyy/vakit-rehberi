#!/usr/bin/env bash
set -euo pipefail

# Run this from the project root if android/ and ios/ folders are not present.
flutter create --project-name vakit_rehberi --platforms=android,ios .

echo "Platform folders created. Now apply the permissions and receiver entries in README.md."
