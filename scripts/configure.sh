#!/usr/bin/env bash

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

if [[ ! -f "$DIR/configure.exe" || "$DIR/configure.cs" -nt "$DIR/configure.exe" ]]; then
  mcs "$DIR/configure.cs" -out:"$DIR/configure.exe" || exit $?
fi

LANG=C mono "$DIR/configure.exe" "$@"
