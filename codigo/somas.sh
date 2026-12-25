#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Refaz o SHA256SUMS que o instalador confere antes de comecar.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."
find firmware ferramentas instalar.sh -type f ! -path '*/__pycache__/*' -print0 |
	LC_ALL=C sort -z | xargs -0 sha256sum > SHA256SUMS
wc -l SHA256SUMS
