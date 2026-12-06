#!/usr/bin/env bash
# Cache-pool budget guard + auto-prune (Round 35).
#
# Called daily by .github/workflows/cache-warm.yml. Keeps the Actions cache pool
# honest: generations of the same key prefix are immutable once a newer run has
# saved them (restore-keys match by prefix), so older run_ids are dead weight.
#
#   pass 1  always: drop 0-byte entries and superseded generations (keep the
#           newest run_id per key lineage)
#   pass 2  only above 9 GB, and only when no other job/build is in progress:
#           keep the two newest lineages per layer family (current + previous
#           pin) and delete the rest
#   report  opens/updates/closes ONE `cache-budget` issue at >8 GB
#
# Env: GITHUB_REPOSITORY (required), GITHUB_RUN_ID (optional, self-exclusion).
set -uo pipefail

REPO=${GITHUB_REPOSITORY:?GITHUB_REPOSITORY required}
RUN_ID=${GITHUB_RUN_ID:-0}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

dump() { gh api "repos/$REPO/actions/caches?per_page=100" > "$work/$1.json"; }

# fam<TAB>grp<TAB>id<TAB>key<TAB>size   (grp = key without the -run_id suffix)
rows() {
  jq -r '.actions_caches[] | [.id, .key, .size_in_bytes] | @tsv' "$work/$1.json" |
  while IFS=$'\t' read -r id key size; do
    case "$key" in
      chromium-sccache-*)  fam=sccache ;;
      chromium-srccache-*) fam=srccache ;;
      termux-depcache-*)   fam=depcache ;;
      *)                   fam=other ;;
    esac
    grp=$(printf '%s' "$key" | sed -E 's/-[0-9]+$//')
    printf '%s\t%s\t%s\t%s\t%s\n' "$fam" "$grp" "$id" "$key" "$size"
  done
}

deleted=0
del() {
  if gh api -X DELETE "repos/$REPO/actions/caches/$1" >/dev/null 2>&1; then
    deleted=$((deleted+1))
  fi
}

# ---- pass 1 ---------------------------------------------------------------
dump c1
rows c1 > "$work/entries.tsv"
awk -F'\t' '$5 == 0 {print $3}' "$work/entries.tsv" > "$work/ids-zero.txt"
sort -t$'\t' -k1,1 -k2,2 -k3,3n "$work/entries.tsv" |
  awk -F'\t' '{last[$1 FS $2] = $3} END {for (k in last) print last[k]}' > "$work/keep.txt"
cut -f3 "$work/entries.tsv" | sort > "$work/all.ids"
sort "$work/keep.txt" > "$work/keep.sorted"
comm -23 "$work/all.ids" "$work/keep.sorted" > "$work/ids-dup.txt"
cat "$work/ids-zero.txt" "$work/ids-dup.txt" > "$work/del1.txt"
while read -r id; do [ -n "$id" ] && del "$id"; done < "$work/del1.txt"
echo "auto-prune pass 1: deleted=${deleted}"

# ---- pass 2 ---------------------------------------------------------------
dump c2
total=$(jq '[.actions_caches[].size_in_bytes] | add // 0' "$work/c2.json")
other_active=$(gh api "repos/$REPO/actions/runs?status=in_progress&per_page=20" \
  --jq "[.workflow_runs[] | select(.id != ($RUN_ID | tonumber))] | length" 2>/dev/null || echo 0)
self_active=$(gh api "repos/$REPO/actions/runs/$RUN_ID/jobs" \
  --jq '[.jobs[] | select(.name != "Cache budget guard (8 GB)") | select(.status == "in_progress")] | length' 2>/dev/null || echo 0)
if [ "$total" -gt 9000000000 ] && [ "${other_active:-0}" -eq 0 ] && [ "${self_active:-0}" -eq 0 ]; then
  rows c2 > "$work/entries2.tsv"
  sort -t$'\t' -k1,1 -k2,2 -k3,3n "$work/entries2.tsv" |
    awk -F'\t' '{last[$1 FS $2] = $3 "\t" $2} END {for (k in last) print k "\t" last[k]}' > "$work/groups.tsv"
  for fam in sccache srccache depcache; do
    awk -F'\t' -v f="$fam" '$1 == f {print $3 "\t" $2}' "$work/groups.tsv" |
      sort -k1,1nr | awk -F'\t' 'NR > 2 {print $2}' > "$work/old-$fam.txt"
    while read -r grp; do
      [ -n "$grp" ] || continue
      awk -F'\t' -v f="$fam" -v g="$grp" '$1 == f && $2 == g {print $3}' "$work/entries2.tsv"
    done < "$work/old-$fam.txt"
  done > "$work/del2.txt"
  while read -r id; do [ -n "$id" ] && del "$id"; done < "$work/del2.txt"
  echo "auto-prune pass 2: deleted=${deleted}"
else
  echo "auto-prune pass 2 skipped (total=$((total/1000000)) MB, other_active=${other_active:-0}, self_active=${self_active:-0})"
fi

# ---- report ---------------------------------------------------------------
dump final
bytes=$(jq '[.actions_caches[].size_in_bytes] | add // 0' "$work/final.json")
count=$(jq '.actions_caches | length' "$work/final.json")
gb=$(( bytes / 1000000000 ))
echo "active caches after prune: ${count}, ${gb} GB (deleted ${deleted})"
open=$(gh issue list -R "$REPO" --label cache-budget --state open --json number --jq '.[0].number // empty')
if [ "$bytes" -gt 8000000000 ]; then
  body="Cache pool is at **${gb} GB / ${count} entries** (8 GB warning, 10 GB hard). Auto-prune kept the newest lineages; manual review may still be needed."
  if [ -n "$open" ]; then
    gh issue comment -R "$REPO" "$open" --body "$body"
  else
    gh issue create -R "$REPO" --title "[cache] pool above 8 GB (${gb} GB, ${count} entries)" --label cache-budget --body "$body"
  fi
elif [ -n "$open" ]; then
  gh issue comment -R "$REPO" "$open" --body "Pool back to **${gb} GB / ${count} entries** after auto-prune — closing."
  gh issue close -R "$REPO" "$open"
fi
