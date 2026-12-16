#!/usr/bin/env bash
set -euo pipefail

# Portable worktree setup for hail-is/hail (Linux ext4 hardlinks & macOS APFS reflinks).
# Finds the main hail checkout via git-common-dir and auto-detects Java 21.

COMMON_GIT_DIR="$(git rev-parse --path-format=absolute --git-common-dir)"
MAIN_REPO="$(dirname "$COMMON_GIT_DIR")"
WORKTREE_DIR="$(git rev-parse --show-toplevel)"

detect_java_21() {
  if [ -n "${JAVA_HOME:-}" ] && [ -x "${JAVA_HOME}/bin/java" ]; then
    if "${JAVA_HOME}/bin/java" -version 2>&1 | grep -qE '"21(\.|")'; then
      printf '%s\n' "$JAVA_HOME"
      return 0
    fi
  fi

  local candidates=(
    "${HOME}/.local/lib/jvm/java-21-openjdk"
    "/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home"
    "/usr/local/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home"
  )
  local c
  for c in "${candidates[@]}"; do
    if [ -x "${c}/bin/java" ]; then
      printf '%s\n' "$c"
      return 0
    fi
  done

  if [ -x /usr/libexec/java_home ]; then
    local mac_java
    if mac_java="$(/usr/libexec/java_home -v 21 2>/dev/null)" && [ -x "${mac_java}/bin/java" ]; then
      printf '%s\n' "$mac_java"
      return 0
    fi
  fi

  return 1
}

JAVA21_HOME="$(detect_java_21 || true)"
if [ -n "$JAVA21_HOME" ]; then
  export JAVA_HOME="$JAVA21_HOME"
  export PATH="${JAVA_HOME}/bin:${PATH}"
fi

make -C hail python-version-info python/README.md

uv venv .venv --python 3.12 --quiet
if [ -x "${MAIN_REPO}/.venv/bin/python" ]; then
  uv pip freeze --python "${MAIN_REPO}/.venv/bin/python" \
    | grep -vE '^-e ' \
    | uv pip install --python .venv/bin/python --quiet -r -
else
  uv pip install --python .venv/bin/python --quiet -r hail/python/pinned-requirements.txt
fi
uv pip install --python .venv/bin/python --no-deps --no-build-isolation --quiet -e hail/python

if [ -n "$JAVA21_HOME" ]; then
  cat <<EOF >> .venv/bin/activate
export JAVA_HOME="${JAVA21_HOME}"
export PATH="\$JAVA_HOME/bin:\$PATH"
EOF
fi

copy_idea_config() {
  [ "$WORKTREE_DIR" = "$MAIN_REPO" ] && return 0

  local rel src dest
  while IFS= read -r -d '' rel; do
    rel="${rel#./}"
    src="${MAIN_REPO}/${rel}"
    dest="${WORKTREE_DIR}/${rel}"
    if [ ! -e "$dest" ]; then
      case "$rel" in
        *.bsp/*.json) [ -d "$(dirname "$(dirname "$dest")")" ] || continue ;;
        *)            [ -d "$(dirname "$dest")" ] || continue ;;
      esac
      mkdir -p "$(dirname "$dest")"
      cp -Rp "$src" "$dest"
      if [ -d "$dest" ]; then
        .venv/bin/python - "$dest" "$MAIN_REPO" "$WORKTREE_DIR" <<'PY'
import os, re, sys
cfg_dir, main_repo, worktree_dir = sys.argv[1:4]
workspace_xml = (
    os.path.join(cfg_dir, "workspace.xml")
    if os.path.basename(cfg_dir) == ".idea"
    else None
)
for root, _, files in os.walk(cfg_dir):
    for name in files:
        path = os.path.join(root, name)
        try:
            with open(path, "r", encoding="utf-8") as f:
                text = f.read()
        except (OSError, UnicodeDecodeError):
            continue
        updated = text.replace(main_repo, worktree_dir)
        if path == workspace_xml:
            updated = re.sub(
                r'^[ \t]*<component name="ProjectId"[^>]*/>\r?\n?',
                "",
                updated,
                flags=re.MULTILINE,
            )
        if updated != text:
            with open(path, "w", encoding="utf-8") as f:
                f.write(updated)
PY
      fi
    fi
  done < <(
    cd "$MAIN_REPO" && find . -maxdepth 4 \
      \( -name .git -o -name .venv -o -name out -o -name node_modules -o -name __pycache__ -o -name build -o -name target \) -prune \
      -o \( -type d \( -name .idea -o -name .run \) -prune -print0 \) \
      -o \( -type f -name '*.iml' -print0 \) \
      -o \( -type f -path '*/.bsp/*.json' -print0 \)
  )
}

copy_idea_config
