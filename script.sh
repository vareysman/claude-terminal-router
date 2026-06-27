#!/usr/bin/env bash
#
# script.sh — switch ~/.claude/settings.json between profiles and launch claude.
#
# Usage:
#   ./script.sh <profile>   # by name:   ./script.sh claude
#   ./script.sh <n>         # by index:  ./script.sh 1
#   ./script.sh             # interactive paged menu
#
# Profiles are discovered as files named settings.<name> next to this script.

set -euo pipefail

PAGE_SIZE=9  # profiles shown per menu page (then 0=exit, 10=next, 11=prev)

usage() {
  cat <<'EOF'
Usage:
  script.sh <profile>   select by name          (e.g. ./script.sh claude)
  script.sh <n>         select by 1-based index (e.g. ./script.sh 1)
  script.sh             interactive paged menu
EOF
}

list_profiles() {
  local i
  for ((i = 0; i < NUM; i++)); do
    printf "  %d - %s\n" "$((i + 1))" "${PROFILES[$i]}"
  done
}

# Directory that holds the settings.<profile> files. Resolved from the script's
# own location so the script works no matter where it's invoked from.
SETTINGS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_SETTINGS="$HOME/.claude/settings.json"

# --- collect profiles -------------------------------------------------------
shopt -s nullglob
PROFILES=()
for f in "$SETTINGS_DIR"/settings.*; do
  name="${f##*/}"          # basename
  name="${name#settings.}" # strip leading "settings."
  [[ -n "$name" ]] && PROFILES+=("$name")
done
shopt -u nullglob

if [[ ${#PROFILES[@]} -eq 0 ]]; then
  echo "No settings.* files found in $SETTINGS_DIR" >&2
  exit 1
fi

NUM=${#PROFILES[@]}
TOTAL_PAGES=$(( (NUM + PAGE_SIZE - 1) / PAGE_SIZE ))

# --- apply a profile: symlink + launch claude -------------------------------
apply_profile() {
  local name="$1"
  local src="$SETTINGS_DIR/settings.$name"

  if [[ ! -f "$src" ]]; then
    echo "Error: no settings file for profile '$name' ($src)" >&2
    return 1
  fi

  mkdir -p "$(dirname "$CLAUDE_SETTINGS")"
  ln -sf "$src" "$CLAUDE_SETTINGS"
  echo "linked: $CLAUDE_SETTINGS -> $src"
  echo "launching claude ..."
  exec claude
}

# --- direct selection via argument ------------------------------------------
if [[ $# -ge 1 ]]; then
  if [[ "$1" == "-h" || "$1" == "--help" ]]; then
    usage
    echo "Available profiles:"
    list_profiles
    exit 0
  fi

  sel="$1"
  if [[ "$sel" =~ ^[0-9]+$ ]]; then
    # numeric argument: 1-based index into the full profile list
    if (( sel >= 1 && sel <= NUM )); then
      apply_profile "${PROFILES[$((sel - 1))]}"
    else
      echo "Error: index '$sel' out of range (1..$NUM)" >&2
      list_profiles >&2
      exit 1
    fi
  else
    # non-numeric: treat as a profile name
    apply_profile "$sel"
  fi
fi

# --- interactive paged menu -------------------------------------------------
page=0

show_menu() {
  local start=$((page * PAGE_SIZE))
  local end=$((start + PAGE_SIZE))
  (( end > NUM )) && end=$NUM

  echo
  echo "Select a profile  (page $((page + 1))/$TOTAL_PAGES):"
  echo
  local i slot
  for (( i = start; i < end; i++ )); do
    slot=$((i - start + 1))
    printf "%d - %s\n" "$slot" "${PROFILES[$i]}"
  done
  echo "0 - exit"
  (( page + 1 < TOTAL_PAGES )) && echo "10 -> next page"
  (( page > 0 ))               && echo "11 <- previous page"
  return 0 # last `(( ))` may return non-zero; keep function status 0 under set -e
}

while true; do
  show_menu
  read -r -p $'please choice [1]: ' choice || exit 0
  choice="${choice:-1}"

  case "$choice" in
    0)
      echo "Bye."
      exit 0
      ;;
    10)
      if (( page + 1 < TOTAL_PAGES )); then page=$((page + 1));
      else echo "No next page." >&2; fi
      ;;
    11)
      if (( page > 0 )); then page=$((page - 1));
      else echo "No previous page." >&2; fi
      ;;
    *[!0-9]*)
      echo "Invalid choice: '$choice'" >&2
      ;;
    *)
      if (( choice >= 1 && choice <= PAGE_SIZE )); then
        idx=$((page * PAGE_SIZE + choice - 1))
        if (( idx < NUM )); then
          apply_profile "${PROFILES[$idx]}"
        else
          echo "No such item." >&2
        fi
      else
        echo "Invalid choice: '$choice'" >&2
      fi
      ;;
  esac
done
