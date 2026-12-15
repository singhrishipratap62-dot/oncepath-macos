#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
command -v git
command -v make
python3 -c 'import sys; sys.exit("Python 3.9+ required" if sys.version_info < (3,9) else 0)'
git rev-parse --show-toplevel
make check
make next
