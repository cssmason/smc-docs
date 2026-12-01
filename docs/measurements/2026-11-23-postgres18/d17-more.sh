#!/usr/bin/env bash
# D17 again, with the pages of the shared table of findings filled to 85 % instead of 100 %: an update of a column that
# no index holds can then stay on its page. Same parts and the same output as d17-run.sh.
set -euo pipefail
cd "$(dirname "$0")"; FF=85 ./d17-run.sh
