#!/usr/bin/env bash
# One lock shared by install.sh and uninstall.sh, so neither runs while the
# other changes this account. Sourced, not run; needs paths.sh.

# Whether PATH is free of symlinks and of ancestors that are not directories,
# including an overridden state root.
lifecycle_safe_path() {
  local path=$1 parent
  [[ "$path" == /* ]] || path="$PWD/$path"
  while [[ "$path" != / ]]; do
    [[ ! -L "$path" ]] || return 1
    parent=${path%/*}
    [[ -n "$parent" ]] || parent=/
    [[ ! -e "$parent" || -d "$parent" ]] || return 1
    path=$parent
  done
}

# Takes the lifecycle lock for the rest of the calling script and sets
# lifecycle_fd. On failure sets lifecycle_lock_error. Children that outlive the
# script must close lifecycle_fd.
# shellcheck disable=SC2034
lifecycle_lock() {
  local lock
  lock="$(aranea_state_root)/lifecycle.lock"
  lifecycle_lock_error=UNSAFE_STATE_PATH
  lifecycle_safe_path "$lock" && [[ ! -e "$lock" || -f "$lock" ]] || return 1
  lifecycle_lock_error=LOCK_WRITE_FAILED
  mkdir -p -- "$(dirname "$lock")" || return 1
  exec {lifecycle_fd}<>"$lock" || return 1
  chmod 600 "$lock" || return 1
  lifecycle_lock_error=LOCK_FAILED
  flock -w 2 -x "$lifecycle_fd" || return 1
  lifecycle_lock_error=''
}
