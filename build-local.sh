#!/bin/bash
set -e
trap 'echo $? > build.exit' EXIT
bash scripts/redmi-build.sh local
