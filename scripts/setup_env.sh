#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FLUTTER_VERSION="${FLUTTER_VERSION:-stable}"

if ! command -v fvm >/dev/null 2>&1; then
  echo "[setup] fvm not found, skipping Flutter version pin (install manually if desired)."
else
  echo "[setup] Ensuring Flutter ${FLUTTER_VERSION} via fvm."
  fvm use "${FLUTTER_VERSION}" --force
fi

if ! command -v melos >/dev/null 2>&1; then
  echo "[setup] Installing melos globally via dart pub."
  dart pub global activate melos
fi

pushd "${REPO_ROOT}" >/dev/null

if [ ! -d .xaml_editor ]; then
  mkdir -p .xaml_editor
fi

if [ ! -f .xaml_editor/workspace_defaults.json ]; then
  cat <<'JSON' > .xaml_editor/workspace_defaults.json
{
  "version": 1,
  "layout": {
    "panes": {
      "toolbox": {"width": 320},
      "canvas": {"flex": 1},
      "propertyGrid": {"width": 360},
      "bindingPanel": {"width": 380},
      "preview": {"height": 280}
    },
    "theme": "system",
    "device": "iphone-15-pro"
  },
  "selection": {"lockedNodes": [], "bookmarks": []},
  "collaboration": {"role": "designer", "commentFilters": []}
}
JSON
fi

echo "[setup] Bootstrapping workspace via melos."
melos run bootstrap

echo "[setup] Fetching schema + generated sources."
melos run schema || true
melos run gen || true

echo "[setup] Formatting + analyzing to verify toolchain."
melos run format || true
melos run analyze || true

popd >/dev/null
