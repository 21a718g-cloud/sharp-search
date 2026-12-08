#!/usr/bin/env bash
# Install sharp-search without Docker (Linux or macOS).
#
#   bash install-nodocker.sh          installs into ~/.sharp-search
#   PREFIX=/opt/ss bash install-nodocker.sh
#
# What it sets up (the same pieces the Dockerfile builds):
#   - a Python 3.12 venv (via uv) holding SearXNG, pinned to the Dockerfile's version
#   - Deno 2.9.8, used to compile challenge/challenge.mjs into the `challenge` binary
#   - a copy of src/ with the SearXNG path made configurable
#   - $PREFIX/sharp-search-mcp, a launcher that sets the env vars and starts server.py
# Needs: bash, git, curl, unzip, an internet connection. About 570 MB of disk.
set -euo pipefail

PREFIX="${PREFIX:-$HOME/.sharp-search}"
SEARXNG_COMMIT="a7163d091"   # searxng 2026.11.23, as in the Dockerfile
DENO_VERSION="2.9.8"          # as in the Dockerfile
PYTHON_VERSION="3.12"         # SearXNG needs 3.11+
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

say() { printf '\n==> %s\n' "$*"; }
need() { command -v "$1" >/dev/null 2>&1 || { echo "Missing required tool: $1" >&2; exit 1; }; }

need git; need curl; need unzip
[ -f "$REPO/src/server.py" ] && [ -f "$REPO/challenge/challenge.mjs" ] || { echo "Run this from a sharp-search checkout." >&2; exit 1; }
mkdir -p "$PREFIX"

say "uv (Python manager)"
if ! command -v uv >/dev/null 2>&1; then
  UV_INSTALL_DIR="$PREFIX/bin"
  curl -LsSf https://astral.sh/uv/install.sh | env UV_UNMANAGED_INSTALL="$UV_INSTALL_DIR" sh
  export PATH="$UV_INSTALL_DIR:$PATH"
fi

say "SearXNG @ $SEARXNG_COMMIT"
if [ ! -d "$PREFIX/searxng/.git" ]; then
  git clone --quiet https://github.com/searxng/searxng.git "$PREFIX/searxng"
fi
git -C "$PREFIX/searxng" fetch --quiet origin "$SEARXNG_COMMIT" 2>/dev/null || true
git -C "$PREFIX/searxng" checkout --quiet "$SEARXNG_COMMIT"

say "Python $PYTHON_VERSION venv and dependencies"
# server.py starts SearXNG with <SEARXNG_DIR>/.venv/bin/granian, so the venv lives there.
uv venv --quiet --python "$PYTHON_VERSION" "$PREFIX/searxng/.venv"
VPY="$PREFIX/searxng/.venv/bin/python"
uv pip install --quiet --python "$VPY" -r "$PREFIX/searxng/requirements.txt" -r "$PREFIX/searxng/requirements-server.txt"
# Imported by fetch.py. Already present in the Docker base image.
uv pip install --quiet --python "$VPY" lxml curl_cffi

say "Deno $DENO_VERSION and the challenge binary"
if [ ! -x "$PREFIX/deno/bin/deno" ]; then
  curl -fsSL https://deno.land/install.sh | env DENO_INSTALL="$PREFIX/deno" sh -s "v$DENO_VERSION" --no-modify-path -y >/dev/null 2>&1
fi
DENO="$PREFIX/deno/bin/deno"
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT
cp "$REPO/challenge/package.json" "$REPO/challenge/deno.lock" "$REPO/challenge/challenge.mjs" "$BUILD/"
( cd "$BUILD" && "$DENO" install --frozen >/dev/null 2>&1 \
  && "$DENO" compile --frozen --no-prompt --allow-env=WS_NO_BUFFER_UTIL,WS_NO_UTF_8_VALIDATE --output challenge challenge.mjs >/dev/null 2>&1 )

say "App files"
mkdir -p "$PREFIX/app"
cp "$REPO/src/server.py" "$REPO/src/fetch.py" "$PREFIX/app/"
cp "$BUILD/challenge" "$PREFIX/app/challenge"   # fetch.py looks for it next to itself
cp "$REPO/searxng/settings.yml" "$PREFIX/settings.yml"
# The only code change: let the SearXNG location come from an env var (default unchanged).
"$VPY" - "$PREFIX/app/server.py" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
old = 'SEARXNG = "/usr/local/searxng"'
new = 'SEARXNG = os.environ.get("SEARXNG_DIR", "/usr/local/searxng")'
if old in text:
    open(path, "w").write(text.replace(old, new))
elif new not in text:
    sys.exit("server.py changed upstream: could not patch the SearXNG path")
PY

say "Launcher"
cat > "$PREFIX/sharp-search-mcp" <<LAUNCH
#!/usr/bin/env bash
# Starts the sharp-search MCP server over stdio. Extra args (--http, --no-fallbacks) are passed on.
export SEARXNG_DIR="$PREFIX/searxng"
export SEARXNG_SETTINGS_PATH="$PREFIX/settings.yml"
export GRANIAN_INTERFACE=wsgi
cd "$PREFIX/app"
exec "$PREFIX/searxng/.venv/bin/python" "$PREFIX/app/server.py" "\$@"
LAUNCH
chmod +x "$PREFIX/sharp-search-mcp"

say "Done"
echo "Launcher: $PREFIX/sharp-search-mcp"
echo "Claude Code: claude mcp add -s user sharp-search -- $PREFIX/sharp-search-mcp"
echo "Codex:       codex mcp add sharp-search -- $PREFIX/sharp-search-mcp"
