#!/bin/bash

# Prints TestFlight "What to Test" notes for a personal TestFlight tag: the
# subject of each commit that's new since the previous dave-testflight-* tag.
#
# Usage: buildscripts/testflight-notes.sh dave-testflight-50
#
# daily-driver gets rebased between builds, so its commits get new hashes each
# time. Commits are compared by what they change instead, ignoring context
# lines and string catalogs, which shift when upstream edits nearby lines.

set -euo pipefail

tag_prefix="dave-testflight-"
max_length=3900 # App Store Connect allows 4000 characters.
housekeeping=(
  ':(exclude)Appcasts'
  ':(exclude)Technotes'
  ':(exclude)xcconfig/common/NetNewsWire_version.xcconfig'
  ':(exclude)xcconfig/common/NetNewsWire_*_target_common.xcconfig' # MARKETING_VERSION
)

tag="${1:?usage: testflight-notes.sh <${tag_prefix}N>}"
number="${tag#"$tag_prefix"}"
if [[ "$tag" != "$tag_prefix"* || ! "$number" =~ ^[0-9]+$ ]]; then
  echo "Not a personal TestFlight tag: $tag" >&2
  exit 1
fi

cd "$(git rev-parse --show-toplevel)"
commit=$(git rev-parse --verify "refs/tags/$tag^{commit}")

# A tag that got no build is sometimes replaced by a new one on the same
# commit, so skip any earlier tags on this commit.
previous=""
for n in $(git tag --list "$tag_prefix*" | sed "s/^$tag_prefix//" | grep -E '^[0-9]+$' | sort -rn); do
  if (( n < number )) && [[ "$(git rev-parse "refs/tags/$tag_prefix$n^{commit}")" != "$commit" ]]; then
    previous="refs/tags/$tag_prefix$n"
    break
  fi
done
if [[ -z "$previous" ]]; then
  echo "No earlier $tag_prefix tag to compare with." >&2
  exit 1
fi

# Prints "<patch ID> <commit>" for each commit in a range.
patch_ids() {
  git log --no-merges --no-color --no-ext-diff --full-index -p -U0 "$1" -- . "${housekeeping[@]}" ':(exclude)*.xcstrings' \
    | git patch-id --stable
}

work_dir=$(mktemp -d)
trap 'rm -r "$work_dir"' EXIT
patch_ids "$commit..$previous" > "$work_dir/old"
patch_ids "$previous..$commit" > "$work_dir/new"
awk 'NR == FNR { old[$1]; next } $1 in old { print $2 }' "$work_dir/old" "$work_dir/new" > "$work_dir/carried-over"

git log --no-merges --no-color --format='%H %s' "$previous..$commit" -- . "${housekeeping[@]}" > "$work_dir/commits"
awk 'FILENAME == ARGV[1] { skip[$1]; next } !($1 in skip) { sub(/^[^ ]+ /, ""); if (!seen[$0]++) print "• " $0 }' \
  "$work_dir/carried-over" "$work_dir/commits" > "$work_dir/subjects"

echo "Changes since ${previous#refs/tags/}:"
echo
if [[ ! -s "$work_dir/subjects" ]]; then
  echo "No app changes."
  exit 0
fi

# Counting bytes keeps this under the limit whatever the locale.
LC_ALL=C awk -v max="$max_length" '
  !full && length_so_far + length($0) + 1 <= max - 100 { print; length_so_far += length($0) + 1; next }
  { full = 1; more++ }
  END { if (more) print "…and " more " more" }
' "$work_dir/subjects"
