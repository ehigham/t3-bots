#!/usr/bin/env bash
set -euo pipefail

# Portable worktree setup for hail-is/hail (Linux ext4 hardlinks & macOS APFS reflinks).
# Finds the main hail checkout via git-common-dir and auto-detects Java 21.

COMMON_GIT_DIR="$(git rev-parse --path-format=absolute --git-common-dir)"
MAIN_REPO="$(dirname "$COMMON_GIT_DIR")"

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
