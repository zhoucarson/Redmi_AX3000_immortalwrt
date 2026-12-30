#!/bin/bash
set -e
trap 'echo $? > lan9.exit' EXIT
bash scripts/redmi-build.sh passwall-lan9
