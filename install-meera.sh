#!/usr/bin/env bash
# install-meera.sh — 1-command FreeLLMAPI installer for Meera's built-in Linux
# (AntiGem-based, prefix /data/data/ai.antigem/files/usr) and plain Termux
# (prefix /data/data/com.termux/files/usr). Nothing is hardcoded to one app.
#
#   bash install-meera.sh              install / update
#   bash install-meera.sh --no-build   skip the production build (use dev mode)
#
# Keeps the global node/npm untouched: FreeLLMAPI runs on the isolated
# Node.js 22 from TUR ($PREFIX/opt/nodejs-22/bin).

set -u

REPO_URL="${FREELLMAPI_REPO_URL:-https://github.com/dipendragupta748-lang/god-gifted-freellm.git}"
APP_DIR="${FREELLMAPI_DIR:-$HOME/god-gifted-freellm}"
DO_BUILD=1
[ "${1:-}" = "--no-build" ] && DO_BUILD=0

say()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m  ✔ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m  ! %s\033[0m\n' "$*"; }
die()  { printf '\n\033[1;31m  ✘ %s\033[0m\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------- 0. prefix
if [ -z "${PREFIX:-}" ]; then
  for p in /data/data/ai.antigem/files/usr /data/data/com.termux/files/usr; do
    [ -d "$p/bin" ] && PREFIX="$p" && break
  done
fi
if [ -z "${PREFIX:-}" ] && command -v pkg >/dev/null 2>&1; then
  PREFIX="$(dirname "$(dirname "$(command -v pkg)")")"
fi
[ -n "${PREFIX:-}" ] && [ -d "$PREFIX/bin" ] || die "Meera/Termux Linux environment not found (PREFIX). Open Meera's built-in Linux terminal and run this again."
export PREFIX
export PATH="$PREFIX/bin:$PATH"
NODE22="$PREFIX/opt/nodejs-22/bin"
ok "Linux prefix: $PREFIX"

command -v pkg >/dev/null 2>&1 || die "'pkg' not found. Run this inside Meera's Linux terminal or Termux."

# ------------------------------------------------- 1. shell rc permissions
# A read-only ~/.zshrc / ~/.bashrc (or one that is a folder) makes shells and
# some installers print permission errors. Fix safely, never delete content.
fix_rc() {
  f="$1"
  [ -e "$f" ] || return 0
  if [ -d "$f" ]; then
    warn "$f is a folder, not a file (left untouched)."
    return 0
  fi
  if [ ! -w "$f" ]; then
    if chmod u+w "$f" 2>/dev/null; then ok "Made $f writable again"; else warn "$f is read-only and could not be changed (ignored)."; fi
  fi
}
fix_rc "$HOME/.zshrc"
fix_rc "$HOME/.bashrc"
fix_rc "$HOME/.profile"
[ -w "$HOME" ] || die "Home folder $HOME is not writable."

# --------------------------------------------------------- 2. packages
say "Updating packages"
pkg update -y >/dev/null 2>&1 || pkg update -y || warn "pkg update had errors, continuing."

if ! ls "$PREFIX"/etc/apt/sources.list.d/tur*.list >/dev/null 2>&1; then
  say "Installing TUR (tur-repo) for the isolated Node.js 22"
  pkg install -y tur-repo || die "Could not install tur-repo. Check internet and retry."
  pkg update -y >/dev/null 2>&1 || true
else
  ok "tur-repo already installed"
fi

say "Installing openssl + git"
pkg install -y openssl git || warn "openssl/git install had errors, continuing."

say "Installing Node.js 22 (isolated) + git"
need=""
[ -x "$NODE22/node" ] || need="$need nodejs-22"
command -v git >/dev/null 2>&1 || need="$need git"
command -v curl >/dev/null 2>&1 || need="$need curl"
if [ -n "$need" ]; then
  # shellcheck disable=SC2086
  pkg install -y $need || die "Could not install:$need"
fi
[ -x "$NODE22/node" ] || die "Node.js 22 not found at $NODE22/node"

N22="$("$NODE22/node" --version)"
"$NODE22/node" -e "require('node:sqlite')" >/dev/null 2>&1 \
  || die "Node.js 22 here is $N22; FreeLLMAPI needs 22.13+ on Android. Run: pkg upgrade -y nodejs-22"
ok "Node.js 22 ready: $N22 (global node untouched: $(command -v node >/dev/null 2>&1 && node --version || echo 'none'))"

# ------------------------------------------------------------- 3. source
SCRIPT_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd || echo "")"
say "Getting FreeLLMAPI source"
if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/package.json" ] && grep -q '"@freellmapi/monorepo"' "$SCRIPT_DIR/package.json" 2>/dev/null; then
  APP_DIR="$SCRIPT_DIR"
  ok "Running from inside the repo: $APP_DIR"
elif [ -d "$APP_DIR/.git" ]; then
  ok "Already downloaded: $APP_DIR (updating)"
  git -C "$APP_DIR" pull --ff-only 2>/dev/null || warn "Could not update (offline or private access). Using existing copy."
elif [ -f "$APP_DIR/package.json" ]; then
  ok "Found existing folder: $APP_DIR"
else
  if ! git clone --depth 1 "$REPO_URL" "$APP_DIR"; then
    cat >&2 <<EOF

  ✘ Could not download $REPO_URL
    This repo is PRIVATE, so git needs a GitHub login on this phone.
    Easy way (no login needed): download the repo ZIP from GitHub in the
    browser (Code → Download ZIP), extract it, and run:
        bash <extracted-folder>/install-meera.sh
    Or log in once with:  pkg install -y gh && gh auth login
EOF
    exit 1
  fi
fi
cd "$APP_DIR" || die "Cannot enter $APP_DIR"
printf '%s\n' "$APP_DIR" > "$HOME/.god-gifted-freellm-dir"

# -------------------------------------------------------- 4. npm install
say "Installing dependencies with Node.js 22 (this can take a few minutes)"
export PATH="$NODE22:$PATH"
# Keep npm from touching global config; use a local cache if HOME cache is bad.
[ -d "$HOME/.npm" ] && [ ! -w "$HOME/.npm" ] && export npm_config_cache="$APP_DIR/.npm-cache"
npm install --no-audit --no-fund || {
  warn "npm install failed once, retrying..."
  npm install --no-audit --no-fund || die "npm install failed. Scroll up for the first red error."
}
[ -x "$APP_DIR/node_modules/.bin/tsx" ] || [ -d "$APP_DIR/node_modules/tsx" ] || die "Dependencies incomplete (tsx missing). Re-run this installer."
ok "Dependencies installed (a better-sqlite3 warning on Android is harmless)"

# --------------------------------------------- 5. build (dashboard on 3001)
BUILT=0
if [ "$DO_BUILD" = 1 ]; then
  say "Building dashboard + server so everything opens on http://localhost:3001"
  if npm run build -w server && npm run build -w client && [ -f server/dist/index.js ] && [ -f client/dist/index.html ]; then
    BUILT=1; ok "Build done — dashboard and API both on port 3001"
  else
    warn "Build failed; will use dev mode instead (dashboard on http://localhost:5173, API on 3001)."
  fi
fi

# ---------------------------------------------------------- 6. launchers
say "Creating commands: freellmapi, freellmapi-bg, freellmapi-stop, freellmapi-status, freellmapi-uninstall"
mkdir -p "$PREFIX/bin"
RUNDIR="$HOME/.god-gifted-freellm"
mkdir -p "$RUNDIR"

cat > "$PREFIX/bin/freellmapi" <<'EOF'
#!/usr/bin/env bash
# Start FreeLLMAPI in the foreground (Ctrl + C to stop)
APP_DIR="$(cat "$HOME/.god-gifted-freellm-dir" 2>/dev/null || echo "$HOME/god-gifted-freellm")"
cd "$APP_DIR" || { echo "FreeLLMAPI folder not found: $APP_DIR"; exit 1; }
export PATH="$PREFIX/opt/nodejs-22/bin:$PATH"
if curl -s -o /dev/null -m 2 "http://127.0.0.1:3001/" 2>/dev/null; then
  echo "FreeLLMAPI already running → http://localhost:3001"
  exit 0
fi
command -v termux-wake-lock >/dev/null 2>&1 && termux-wake-lock >/dev/null 2>&1
if [ -f server/dist/index.js ] && [ -f client/dist/index.html ]; then
  echo "FreeLLMAPI: dashboard + API → http://localhost:3001"
  exec node server/dist/index.js
else
  echo "FreeLLMAPI (dev): dashboard → http://localhost:5173 , API → http://localhost:3001"
  exec npm run dev
fi
EOF

cat > "$PREFIX/bin/freellmapi-bg" <<'EOF'
#!/usr/bin/env bash
# Start FreeLLMAPI in the background (log: ~/.god-gifted-freellm/freellmapi.log)
RUNDIR="$HOME/.god-gifted-freellm"; mkdir -p "$RUNDIR"
PIDF="$RUNDIR/freellmapi.pid"; LOG="$RUNDIR/freellmapi.log"
if [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF")" 2>/dev/null; then
  echo "FreeLLMAPI already running in background (PID $(cat "$PIDF")) → http://localhost:3001"; exit 0
fi
if curl -s -o /dev/null -m 2 "http://127.0.0.1:3001/" 2>/dev/null; then
  echo "Something is already serving on port 3001 → http://localhost:3001"; exit 0
fi
command -v termux-wake-lock >/dev/null 2>&1 && termux-wake-lock >/dev/null 2>&1
if command -v setsid >/dev/null 2>&1; then
  setsid nohup "$PREFIX/bin/freellmapi" >"$LOG" 2>&1 < /dev/null &
else
  nohup "$PREFIX/bin/freellmapi" >"$LOG" 2>&1 < /dev/null &
fi
echo $! > "$PIDF"
for i in $(seq 1 60); do
  if curl -s -o /dev/null -m 2 "http://127.0.0.1:3001/" 2>/dev/null; then
    echo "FreeLLMAPI started (PID $(cat "$PIDF")) → http://localhost:3001"; exit 0
  fi
  kill -0 "$(cat "$PIDF")" 2>/dev/null || break
  sleep 1
done
echo "FreeLLMAPI did not answer yet. Last log lines:"; tail -n 25 "$LOG"; exit 1
EOF

cat > "$PREFIX/bin/freellmapi-stop" <<'EOF'
#!/usr/bin/env bash
# Stop background FreeLLMAPI
RUNDIR="$HOME/.god-gifted-freellm"; PIDF="$RUNDIR/freellmapi.pid"
stopped=0
if [ -f "$PIDF" ]; then
  pid="$(cat "$PIDF")"
  if kill -0 "$pid" 2>/dev/null; then
    kill -- "-$pid" 2>/dev/null || kill "$pid" 2>/dev/null
    sleep 2
    kill -0 "$pid" 2>/dev/null && { kill -9 -- "-$pid" 2>/dev/null || kill -9 "$pid" 2>/dev/null; }
    stopped=1
  fi
  rm -f "$PIDF"
fi
# Also stop a foreground/dev instance still holding port 3001 (only our node)
APP_DIR="$(cat "$HOME/.god-gifted-freellm-dir" 2>/dev/null || echo "$HOME/god-gifted-freellm")"
for p in $(pgrep -f "$APP_DIR" 2>/dev/null); do
  [ "$p" = "$$" ] && continue
  kill "$p" 2>/dev/null && stopped=1
done
command -v termux-wake-unlock >/dev/null 2>&1 && termux-wake-unlock >/dev/null 2>&1
[ "$stopped" = 1 ] && echo "FreeLLMAPI stopped." || echo "FreeLLMAPI was not running."
EOF

cat > "$PREFIX/bin/freellmapi-status" <<'EOF'
#!/usr/bin/env bash
if curl -s -o /dev/null -m 2 "http://127.0.0.1:3001/" 2>/dev/null; then
  echo "FreeLLMAPI is RUNNING → http://localhost:3001"
else
  echo "FreeLLMAPI is NOT running. Start it with: freellmapi-bg"
fi
EOF

cat > "$PREFIX/bin/freellmapi-uninstall" <<'EOF'
#!/usr/bin/env bash
# Remove FreeLLMAPI, its data and launchers. Add --with-node22 to also remove Node.js 22.
APP_DIR="$(cat "$HOME/.god-gifted-freellm-dir" 2>/dev/null || echo "$HOME/god-gifted-freellm")"
"$PREFIX/bin/freellmapi-stop" >/dev/null 2>&1
if [ -d "$APP_DIR" ]; then
  bk="$HOME/freellmapi-data-backup-$(date +%Y%m%d-%H%M%S)"
  if [ -d "$APP_DIR/server/data" ]; then mkdir -p "$bk" && cp -a "$APP_DIR/server/data" "$bk/" && echo "Data backup saved: $bk"; fi
  rm -rf "$APP_DIR" && echo "Removed $APP_DIR"
fi
rm -f "$HOME/.god-gifted-freellm-dir"
rm -rf "$HOME/.god-gifted-freellm"
if [ "${1:-}" = "--with-node22" ]; then
  pkg uninstall -y nodejs-22; rm -rf "$PREFIX/opt/nodejs-22"; echo "Removed Node.js 22"
fi
rm -f "$PREFIX/bin/freellmapi" "$PREFIX/bin/freellmapi-bg" "$PREFIX/bin/freellmapi-status" "$PREFIX/bin/freellmapi-uninstall"
echo "FreeLLMAPI uninstalled. (Global node/npm were never touched.)"
rm -f "$PREFIX/bin/freellmapi-stop"
EOF

chmod +x "$PREFIX/bin/freellmapi" "$PREFIX/bin/freellmapi-bg" "$PREFIX/bin/freellmapi-stop" \
  "$PREFIX/bin/freellmapi-status" "$PREFIX/bin/freellmapi-uninstall"
for c in freellmapi freellmapi-bg freellmapi-stop freellmapi-status freellmapi-uninstall; do
  bash -n "$PREFIX/bin/$c" || die "Launcher $c has a syntax error"
done
ok "Commands ready"

# ------------------------------------------------------------ 7. test run
say "Starting FreeLLMAPI in background to check it works"
"$PREFIX/bin/freellmapi-bg" || warn "Server did not start. See ~/.god-gifted-freellm/freellmapi.log"

DASH="http://localhost:3001"
[ "$BUILT" = 1 ] || DASH="http://localhost:5173 (dev mode)"

cat <<EOF

============================================================
  FreeLLMAPI installed for Meera  ✔
============================================================
Start (background):  freellmapi-bg
Start (foreground):  freellmapi        (Ctrl + C to stop)
Check:               freellmapi-status
Stop:                freellmapi-stop
Remove:              freellmapi-uninstall

NEXT STEPS
1. Open in browser:  $DASH
   First time: create your local dashboard account.
2. Open "Keys" → add FREE API keys of providers (Groq, OpenRouter,
   Google Gemini, Cerebras, Mistral ...). Set Fallback Chain order.
3. Copy the "Unified API Key" from the Keys page.
4. Meera → Settings → Claude Code → Custom Providers → add:
      Name      : FreeLLMAPI
      Base URL  : http://localhost:3001
      API key   : <Unified API Key>
      Key mode  : Bearer token
   Models: type a model id (e.g. auto) and tap the  +  button.
5. In Claude Code chat pick that model. Keep FreeLLMAPI running
   (freellmapi-bg) while using Claude Code.

Note: Base URL is http://localhost:3001 WITHOUT /v1, because
Claude Code itself calls <Base URL>/v1/messages.
============================================================
EOF
