#!/bin/bash

set -e

# OVERVIEW:
# Downloads scripts from https://github.com/honghaoz/ChouTi.

# resolve the repo from this script's location so download-scripts works from
# any directory.
#
# CDPATH= and >/dev/null keep an exported CDPATH from printing the
# directory into REPO_ROOT. unset GIT_DIR so a linked worktree hook cannot
# make --show-toplevel return the current directory
if [ -z "${BASH_SOURCE[0]:-}" ]; then
  echo "Error: download-scripts must be run as a file, not piped to bash." >&2
  exit 1
fi
REPO_ROOT=$(CDPATH= cd -- "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null && unset GIT_DIR && git rev-parse --show-toplevel) || exit 1
if [ ! -f "$REPO_ROOT/scripts/download-scripts.sh" ]; then
  echo "Error: resolved $REPO_ROOT does not look like the repository root." >&2
  exit 1
fi
cd "$REPO_ROOT" || exit 1

# branch of ChouTi
BRANCH="master"

# an array of scripts to download
declare -a scripts=(
  "scripts/download-bin/download-bin-helpers.sh"
  "scripts/download-bin/download-bins.sh"
  "scripts/download-bin/download-swiftformat.sh"
  "scripts/download-bin/download-swiftlint.sh"
  "scripts/download-bin/download-xcbeautify.sh"
  "scripts/git/install-git-hooks.sh"
  "scripts/git/git-hooks/post-checkout"
  "scripts/git/git-hooks/post-merge"
  "scripts/git/git-hooks/pre-commit"
  "scripts/git/git-hooks/prepare-commit-msg"
  "scripts/imports/group-imports.sh"
  "scripts/imports/group-imports.swift"
  "scripts/imports/ImportGroups.swift"
  "scripts/swift-package/build-package-xcodebuild.sh"
  "scripts/swift-package/test-package.sh"
  "scripts/swift-package/test-package-xcodebuild.sh"
  "scripts/swift-package/update-packages.sh"
  "scripts/xcodebuild/build-project.sh"
  "scripts/filter-lcov.sh"
  "scripts/format.sh"
  "scripts/lint.sh"
  "scripts/retry.sh"
  "scripts/swiftformat-beautify"
  "scripts/swiftlint-beautify"
)

# --retry covers timeouts and HTTP 408/429/5xx. --retry-all-errors is required
# for a dropped connection (curl 56), and with -f it also retries 4xx.
# --connect-timeout bounds a hung connect. --speed-limit 1024 and
# --speed-time 30 abort a transfer slower than 1024 bytes/s for 30 seconds,
# so a stall is retryable without capping a slow but progressing download.
#
# --retry-max-time only limits when a new retry may start.
#
# keep this array in sync with the same flags in scripts/bootstrap.sh
CURL_RETRY=(
  -fsSL
  --retry 5
  --retry-all-errors
  --retry-delay 2
  --retry-max-time 90
  --connect-timeout 10
  --speed-limit 1024
  --speed-time 30
)

# the EXIT trap removes the temp directory, and a copy in progress, on success,
# failure and interruption
tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/download-scripts.XXXXXX")
copy_tmp=""
trap 'rm -rf "$tmp_dir"; if [ -n "$copy_tmp" ]; then rm -f "$copy_tmp"; fi' EXIT

# one archive download replaces a request per script, which avoids the burst of
# requests that gets rate limited. a token uses the API, whose rate limit is
# higher, and without one the public archive is used
token="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
if [ -n "$token" ]; then
  # a stale or rejected token would otherwise fail bootstrap, so fall back to the
  # public archive, which serves the same public repository
  if ! curl "${CURL_RETRY[@]}" \
    -H "Authorization: Bearer $token" \
    -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/honghaoz/ChouTi/tarball/$BRANCH" \
    -o "$tmp_dir/chouti.tar.gz"; then
    echo "Warning: authenticated download of ChouTi failed, falling back to the public archive." >&2
    curl "${CURL_RETRY[@]}" \
      "https://github.com/honghaoz/ChouTi/archive/refs/heads/$BRANCH.tar.gz" \
      -o "$tmp_dir/chouti.tar.gz"
  fi
else
  curl "${CURL_RETRY[@]}" \
    "https://github.com/honghaoz/ChouTi/archive/refs/heads/$BRANCH.tar.gz" \
    -o "$tmp_dir/chouti.tar.gz"
fi

mkdir "$tmp_dir/archive"
# extract only scripts, the rest of ChouTi is not needed
tar -xzf "$tmp_dir/chouti.tar.gz" -C "$tmp_dir/archive" '*/scripts'

# the archive wraps everything in one top-level directory, named differently by
# the API and the public archive, so find it instead of assuming its name
archive_root=""
for entry in "$tmp_dir/archive"/*/; do
  if [ -d "$entry" ]; then
    archive_root="${entry%/}"
  fi
done
if [ -z "$archive_root" ]; then
  echo "Error: unexpected layout in the ChouTi archive." >&2
  exit 1
fi

# Copies a file from the extracted archive into the repo.
function copy_file() {
  local script_path="$1"
  echo "Copying $script_path"
  mkdir -p "$(dirname "$script_path")"

  # write to a temp file so a failed copy can't replace a previously
  # downloaded script
  copy_tmp=$(mktemp "$script_path.XXXXXX")
  cp "$archive_root/$script_path" "$copy_tmp"

  # mktemp creates 0600, so chmod +x would leave 0711, and a script can't run
  # without the read bit if another user executes it
  chmod 755 "$copy_tmp"

  mv "$copy_tmp" "$script_path"
  copy_tmp=""
}

# download each script
for script_path in "${scripts[@]}"; do
  if [[ "$script_path" == */ ]]; then
    dir_path="${script_path%/}"
    if [ ! -d "$archive_root/$dir_path" ]; then
      echo "Error: $script_path is missing from the ChouTi archive." >&2
      exit 1
    fi
    # list into a file first, so a failed listing stops the script instead of
    # looking like an empty directory
    find "$archive_root/$dir_path" -type f > "$tmp_dir/files"
    while IFS= read -r file; do
      copy_file "${file#"$archive_root"/}"
    done < "$tmp_dir/files"
  else
    # path is a file
    if [ ! -f "$archive_root/$script_path" ]; then
      echo "Error: $script_path is missing from the ChouTi archive." >&2
      exit 1
    fi
    copy_file "$script_path"
  fi
done
