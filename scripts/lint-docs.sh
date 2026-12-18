#!/usr/bin/env bash
# Markdown textlint + (macOS 等) DocC HTML 生成の検証。
#
# - 対象: README / CHANGELOG / docs / S2JSourceList.docc
# - 生成物: docs:docc → .build/docs/S2JSourceList/ (Ubuntu 等 Swift 無し CI ではスキップ)
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DOCC_MD="$ROOT/Sources/S2JSourceList/S2JSourceList.docc"

echo "== lint:docs (textlint) =="
s2j-docs-linter \
  ./README.md \
  ./CHANGELOG.md \
  ./docs/*.md \
  ./docs/**/*.md \
  "$DOCC_MD"/*.md

if xcode-select -p &>/dev/null && command -v swift &>/dev/null && command -v xcrun &>/dev/null; then
  echo "== lint:docs (docs:docc → .build/docs/S2JSourceList) =="
  "$ROOT/scripts/build-docc.sh"
else
  echo "info: Swift/Xcode が無いため docs:docc をスキップ (DocC 生成は swift-quality の lint:swift で検証)"
fi