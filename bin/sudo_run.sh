#!/bin/bash
set -euo pipefail

if [[ $# -eq 0 ]]; then
  printf 'Usage: %s SCRIPT [ARGUMENTS...]\n' "$0" >&2
  exit 64
fi

# Run from the target project. Bundler reads its local path configuration.
helper_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../lib" && pwd)
export BUNDLE_FROZEN=true
exec bundle exec ruby -I"$PWD/lib" -e '
require File.join(ARGV.shift, "elx_app/root_utils")
program = ARGV.shift
command = ElxApp::RootUtils.sudo_command(program: program, argv: ARGV)
exec(*command)
' -- "$helper_dir" "$@"
