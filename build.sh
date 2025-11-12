#!/usr/bin/env bash
set -euo pipefail

python build_vscode.py
uv build
