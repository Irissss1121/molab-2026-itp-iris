#!/bin/zsh
# Start the public guest page for the Final. Close this window to stop sharing.
set -eu
cd -- "${0:A:h}"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
exec python3 server.py --internet "$@"
