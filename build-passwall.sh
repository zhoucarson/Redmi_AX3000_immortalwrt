#!/bin/bash
set -e
trap 'echo $? > passwall.exit' EXIT
bash scripts/redmi-build.sh passwall
