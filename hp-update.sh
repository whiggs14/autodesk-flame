#!/bin/bash
# Higgins Post native plugins for Flame - installer / updater / uninstaller.
#   bash hp-update.sh                 interactive: shows what is installed vs the latest release, asks what to do
#   bash hp-update.sh --check         only show the table
#   bash hp-update.sh --all [--yes]   install / update every plugin (--yes answers the installers' prompts with their defaults)
#   bash hp-update.sh --only lensblur,faceuv,pixelspread,hooks   (hooks = the Flame hooks kit: Setup, Render Monitor, auto-refresh)
#   --force   install even while the engine renders (the engine kits and the hooks kit restart it; normally they wait)
#   --allow-running-flame   install or uninstall even while Flame is open (separate from --force; prefer quitting Flame first)
#   bash hp-update.sh --uninstall lensblur,faceuv | --uninstall all [--purge]   (--purge also removes the shared engine + models)
#   --flame 2027.1   install the builds for that Flame version (default: the newest Flame on this machine; Higgins Post
#                    Updates in Flame passes the Flame it runs in)
# macOS (Apple Silicon) and Rocky Linux. Needs curl, unzip, sudo and a Python 3 (Flame's own will do). Releases: https://github.com/whiggs14/autodesk-flame/releases
set -u
REPO="whiggs14/autodesk-flame"
API="https://api.github.com/repos/$REPO/releases?per_page=100"
case "$(uname -s)" in
  Darwin) OS=mac; SUFFIX=Tester; PLUGIN_DIR=/Library/OFX/Plugins; ENGINE_DEFAULT=/Users/Shared/MatteLTXNative;;
  Linux)  OS=linux; SUFFIX=Linux; PLUGIN_DIR=/usr/OFX/Plugins; ENGINE_DEFAULT=/opt/MatteLTXNative;;
  *) echo "Unsupported OS: $(uname -s)"; exit 1;;
esac
STATE_DIR="$HOME/.aifx"; STATE="$STATE_DIR/installed.json"; mkdir -p "$STATE_DIR"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/hp-update.XXXXXX") || { echo "ERROR: could not create temp directory" >&2; exit 1; }
chmod 700 "$WORK"; _HP_KEEPALIVE=""; trap 'rm -rf "$WORK"; [ -z "$_HP_KEEPALIVE" ] || kill "$_HP_KEEPALIVE" 2>/dev/null' EXIT   # [hpkeep] the sudo keep-alive stops with the updater
bold() { printf "\033[1m%s\033[0m\n" "$*"; }
fail() { printf "\033[31mERROR: %s\033[0m\n" "$*"; exit 1; }
for t in curl unzip; do command -v "$t" >/dev/null || fail "$t is needed"; done
# [hppy] a Python 3 that really runs: the Manager's own (HP_PYTHON), else Flame's, else python3 on the PATH. On a Mac without the
# Command Line Tools /usr/bin/python3 is only a stub ("xcrun: error: invalid active developer path"): the name alone proves nothing.
PY=""
for _c in "${HP_PYTHON:-}" $(ls -d /opt/Autodesk/python/*/bin/python3 2>/dev/null | sort -r) "$(command -v python3 2>/dev/null)"; do
  [ -n "$_c" ] && [ -x "$_c" ] && "$_c" -c 'import json, re, socket, sys' >/dev/null 2>&1 && { PY="$_c"; break; }
done
[ -n "$PY" ] || fail "no working Python 3 found (Flame's own in /opt/Autodesk/python, or python3). On a Mac: xcode-select --install"

MODE=menu; ONLY=""; YES=0; PURGE=0; UNINSTALL=""; FORCE=0; ALLOW_RUNNING_FLAME="${AIFX_ALLOW_RUNNING_FLAME:-0}"; REQUIRE_SHA256=0; HOOKS_TOUCHED=0; FLAME_SEL="${AIFX_FLAME_VERSION:-}"
HOOKS_DIR=/opt/Autodesk/shared/python/aifx_context
while [ $# -gt 0 ]; do
  case "$1" in
    --check) MODE=check;; --all) MODE=all;;
    --only) [ $# -ge 2 ] || fail "--only requires a plugin list"; MODE=only; ONLY="$2"; shift;;
    --yes|-y) YES=1;;
    --uninstall) [ $# -ge 2 ] || fail "--uninstall requires a plugin list or 'all'"; MODE=uninstall; UNINSTALL="$2"; shift;;
    --purge) PURGE=1;; --force) FORCE=1;; --allow-running-flame) ALLOW_RUNNING_FLAME=1; export AIFX_ALLOW_RUNNING_FLAME=1;; --require-sha256) REQUIRE_SHA256=1;;
    --engine-root) [ $# -ge 2 ] || fail "--engine-root requires a folder path"; export AIFX_ENGINE_ROOT="$2"; shift;;
    --model-search) [ $# -ge 2 ] || fail "--model-search requires a folder path"; export AIFX_MODEL_SEARCH="$2"; shift;;
    --flame) [ $# -ge 2 ] || fail "--flame requires a version (e.g. 2027.2)"; FLAME_SEL="$2"; shift;;
    -h|--help) sed -n 2,12p "$0"; exit 0;; *) fail "unknown option $1";;
  esac; shift
done

# ---- the Flame versions on this machine: Flame / Flare / Flame Assist in /opt/Autodesk, each read from its VERSION file
"$PY" - > "$WORK/flames.txt" <<'EOF' || fail "could not list the Flame versions in /opt/Autodesk"
import os, re
root = "/opt/Autodesk"; seen = {}
def fv(s):
    m = re.match(r"(\d{4})(?:\.(\d+))?(?:\.(\d+))?(?:\.pr(\d+))?", s or "")
    return tuple(int(x or 0) for x in m.groups()) if m else (0, 0, 0, 0)
try:
    names = os.listdir(root)
except OSError:
    names = []
for n in names:
    m = re.match(r"^(flame|flare|flameassist|flame_assist)_(\d{4}\S*)$", n)
    if not m:
        continue
    p = os.path.realpath(os.path.join(root, n))
    if not os.path.isdir(os.path.join(p, "bin")):
        continue
    v = m.group(2)
    try:
        mm = re.search(r'VERSION\s+"([^"]+)"', open(os.path.join(p, "VERSION")).read())
        if mm:
            v = mm.group(1)
    except OSError:
        pass
    seen[(m.group(1), v)] = p
for (app, v), p in sorted(seen.items(), key=lambda kv: fv(kv[0][1])):
    print(app, v, p)
EOF
FLAMES=$(awk '{print $1" "$2}' "$WORK/flames.txt" | paste -sd, - | sed 's/,/, /g')
if [ -n "$FLAME_SEL" ]; then FLAME_TARGET="$FLAME_SEL"; else FLAME_TARGET=$(tail -1 "$WORK/flames.txt" | awk '{print $2}'); fi
if [ -n "$FLAMES" ]; then bold "Flame on this machine: $FLAMES"; else echo "No Flame found in /opt/Autodesk - installing the default builds."; fi
if [ -n "$FLAME_TARGET" ]; then
  how=""; [ -z "$FLAME_SEL" ] && [ "$(wc -l < "$WORK/flames.txt" | tr -d ' ')" -gt 1 ] && how=" (the newest here; --flame <version> for another)"
  echo "  Installing the builds for Flame $FLAME_TARGET$how"
  [ -n "$FLAME_SEL" ] && [ -s "$WORK/flames.txt" ] && ! awk '{print $2}' "$WORK/flames.txt" | grep -qx "$FLAME_SEL" && echo "  (Flame $FLAME_SEL is not installed on this machine)"
  [ "$(awk '{split($2, v, "."); print v[1]"."v[2]}' "$WORK/flames.txt" | sed 's/\.pr[0-9]*$/.0/' | sort -u | wc -l | tr -d ' ')" -gt 1 ] && \
    echo "  Every Flame here shares one set of plugins and hooks; they adapt to the Flame they run in."
fi
# ---- the latest release of every plugin for this OS: "<kit> <version> <url> <title>"
bold "Checking the latest releases on GitHub ..."
if [ -n "${AIFX_RELEASES_JSON:-}" ]; then
  cp "$AIFX_RELEASES_JSON" "$WORK/releases.json"     # testing: a saved release list
else
  # Paginate through all releases (repo exceeds 100 releases); fail cleanly if any page fails
  "$PY" - "$API" "$WORK/releases.json" <<'PYEOF' || fail "could not read complete release list from GitHub (api.github.com)"
import json, subprocess, sys
base_url, out_path = sys.argv[1], sys.argv[2]
all_rels = []
completed = False
for page in range(1, 50):
    sep = "&" if "?" in base_url else "?"
    url = f"{base_url}{sep}page={page}"
    p = subprocess.run(["curl", "-fsSL", "-H", "Accept: application/vnd.github+json", url], capture_output=True)
    if p.returncode != 0:
        err = p.stderr.decode(errors="replace").strip().splitlines()
        hint = " (GitHub allows 60 checks an hour - try again later)" if b"403" in p.stderr else ""
        sys.stderr.write(f"GitHub API request failed on page {page}: {err[-1][:180] if err else 'curl error'}{hint}\n")
        sys.exit(1)
    try:
        chunk = json.loads(p.stdout)
    except ValueError:
        sys.stderr.write(f"GitHub API returned invalid JSON on page {page}\n")
        sys.exit(1)
    if not isinstance(chunk, list):
        sys.stderr.write(f"GitHub API returned unexpected payload on page {page}\n")
        sys.exit(1)
    if not chunk:
        completed = True
        break
    all_rels.extend(chunk)
    if len(chunk) < 100:
        completed = True
        break
if not completed:
    sys.stderr.write("GitHub API release pagination exceeded page limit; refusing truncated list\n")
    sys.exit(1)
with open(out_path, "w") as f:
    json.dump(all_rels, f)
PYEOF
fi
"$PY" - "$WORK/releases.json" "$SUFFIX" "${FLAME_TARGET:-}" "$WORK" > "$WORK/latest.txt" <<'EOF'
import json, os, re, sys
rels = json.load(open(sys.argv[1])); suffix = sys.argv[2]; target = sys.argv[3]; work = sys.argv[4]
# <Kit>-<Tester|Linux|Hotfix>-<version>[-Flame<major.minor>].zip   (Hotfix = the Flame hooks kit, Mac + Linux)
pat = re.compile(r"^([A-Za-z0-9]+)-(Tester|Linux|Hotfix)-([0-9][0-9.]*?)(?:-Flame([0-9][0-9.]*))?\.zip$")
def vt(v): return tuple(int(x) for x in v.split(".") if x)
def fv(s):
    m = re.match(r"(\d{4})(?:\.(\d+))?(?:\.(\d+))?(?:\.pr(\d+))?", s or "")
    return tuple(int(x or 0) for x in m.groups()) if m else (0, 0, 0, 0)
T = fv(target)[:2] if target else None
MIN = {"*": "2025"}                      # the oldest Flame (major.minor) a kit is offered for; the hooks need Flame's Python 3.11+
best = {}; blocked = {}
for r in rels:
    if r.get("draft") or r.get("prerelease"): continue
    assets = r.get("assets", [])
    by_name = {a["name"]: a["browser_download_url"] for a in assets if a.get("name") and a.get("browser_download_url")}
    sums_url = next((by_name[n] for n in ("SHA256SUMS", "SHA256SUMS.txt", "checksums.sha256") if n in by_name), "")
    for a in assets:
        m = pat.match(a["name"])
        if not m or (m.group(2) != suffix and not (m.group(1) == "FlameHooks" and m.group(2) == "Hotfix")): continue
        kit, ver, tag = m.group(1), m.group(3), m.group(4)
        if T is not None and tag and fv(tag)[:2] > T:                    # a build made for a newer Flame than this one
            if kit not in blocked or fv(tag) < fv(blocked[kit][1]): blocked[kit] = (ver, tag)
            continue
        need = MIN.get(kit, MIN["*"])
        if T is not None and T < fv(need)[:2]:
            if kit not in blocked or vt(ver) > vt(blocked[kit][0]): blocked[kit] = (ver, need)
            continue
        key = (vt(ver), fv(tag)[:2] if tag else (0, 0))                  # the newest kit; for that version the closest Flame build
        if kit not in best or key > best[kit][0]:
            sha_url = by_name.get(a["name"] + ".sha256", "") or sums_url
            best[kit] = (key, ver, a["browser_download_url"], r.get("name", ""), tag or "", a["name"], sha_url)
for kit in sorted(best):
    _, ver, url, title, tag, aname, sha_url = best[kit]
    print(kit, ver, url, title.replace(" ", "_"))
with open(os.path.join(work, "sha_urls.txt"), "w") as f:
    for kit in sorted(best):
        _, _, _, _, _, aname, sha_url = best[kit]
        if sha_url: f.write(f"{kit} {aname} {sha_url}\n")
with open(os.path.join(work, "blocked.txt"), "w") as f:
    for kit in sorted(blocked):
        if kit not in best: f.write(f"{kit} {blocked[kit][0]} {blocked[kit][1]}\n")
with open(os.path.join(work, "tags.txt"), "w") as f:
    for kit in sorted(best):
        if best[kit][4]: f.write(f"{kit} {best[kit][4]}\n")
notes = []
if T is not None:
    if T < (2026, 1): notes.append("Flame before 2026.1: Input Colour 'Auto' cannot read the clip's colour tag - set the plate's colour on each node.")
    if T < (2027, 0): notes.append("Flame before 2027: the plugins are built and tested on Flame 2027; Camera Track cannot read the lens from the clip's metadata.")
    if T < (2027, 2): notes.append("Flame before 2027.2: the hooks work from Flame's idle timer (no background thread) and see a batch change within 10 s; "
                                  "Camera Track's dense cloud comes into Action as points (no Gaussian Splats node).")
with open(os.path.join(work, "flame_notes.txt"), "w") as f:
    f.write("".join(n + "\n" for n in notes))
EOF
if [ ! -s "$WORK/latest.txt" ]; then
  [ -s "$WORK/blocked.txt" ] && fail "Flame $FLAME_TARGET is older than these plugins support (Flame $(awk '{print $3}' "$WORK/blocked.txt" | sort -u | head -1) or newer)"
  fail "no releases found for $SUFFIX"
fi

installed_version() {   # the version stamped by the kit (bundle / hooks folder), else recorded by this script; "present" = installed without a version; "-" = absent
  local kit="$1" v rec
  rec=$("$PY" - "$STATE" "$kit" <<'PYEOF' 2>/dev/null
import json, os, sys
p, k = sys.argv[1], sys.argv[2]
d = json.load(open(p)) if os.path.exists(p) else {}
print(d.get(k, ""))
PYEOF
)
  if [ "$kit" = FlameHooks ]; then
    [ -f "$HOOKS_DIR/aifx_setup.py" ] || [ -f "$HOOKS_DIR/aifx_autorefresh.py" ] || { echo "-"; return; }
    v=$(cat "$HOOKS_DIR/hooks_version.txt" 2>/dev/null | tr -dc '0-9.')
  else
    [ -d "$PLUGIN_DIR/$kit.ofx.bundle" ] || { echo "-"; return; }
    v=$(cat "$PLUGIN_DIR/$kit.ofx.bundle/Contents/Resources/kit_version.txt" 2>/dev/null | tr -dc '0-9.')
  fi
  [ -n "$v" ] || v="$rec"
  if [ -n "$v" ]; then echo "$v"; else echo "present"; fi
}
# exit 0 when no engine on this machine is rendering; else 1, printing "<engine folder> <jobs>" for each busy one
engine_idle() { "$PY" - "$PLUGIN_DIR" "$ENGINE_DEFAULT" <<'EOF'
import glob, json, os, socket, sys
roots = []
for p in glob.glob(os.path.join(sys.argv[1], "*.ofx.bundle", "Contents", "Resources", "engine_root.txt")):
    try: r = open(p).read().strip()
    except OSError: continue
    if r and r not in roots: roots.append(r)
if sys.argv[2] not in roots: roots.append(sys.argv[2])
busy = 0
for r in roots:
    sock = os.path.join(r, "run", "engine.sock")
    if not os.path.exists(sock): continue
    try:
        c = socket.socket(socket.AF_UNIX); c.settimeout(3); c.connect(sock); c.sendall(b'{"cmd": "jobs"}\n'); buf = b""
        while b"\n" not in buf:
            d = c.recv(1 << 20)
            if not d: break
            buf += d
        c.close()
        n = sum(1 for j in json.loads(buf.decode().split("\n")[0]).get("jobs", []) if j.get("state") in ("running", "queued"))
    except Exception:
        n = 0                                     # no answer: no engine running there
    if n: print(r, n); busy += n
sys.exit(1 if busy else 0)
EOF
}
record_version() { "$PY" - "$STATE" "$1" "$2" <<'EOF'
import json, os, sys
p, kit, ver = sys.argv[1:]
d = json.load(open(p)) if os.path.exists(p) else {}
if ver: d[kit] = ver
else: d.pop(kit, None)
json.dump(d, open(p, "w"), indent=1)
EOF
}
vgt() { "$PY" -c "import sys; a=[int(x) for x in sys.argv[1].split('.') if x]; b=[int(x) for x in sys.argv[2].split('.') if x]; sys.exit(0 if a>b else 1)" "$1" "$2"; }

# ---- the table
echo; printf "  %-24s %-12s %-12s %s\n" "plugin" "installed" "latest" ""; printf "  %-24s %-12s %-12s %s\n" "------" "---------" "------" ""
TODO=""
while read -r kit ver url title; do
  cur=$(installed_version "$kit"); what=""
  if [ "$cur" = "-" ]; then what="(not installed)"
  elif [ "$cur" = "present" ]; then what="UPDATE? (version unknown)"
  elif vgt "$ver" "$cur"; then what="UPDATE"
  else what="up to date"; fi
  printf "  %-24s %-12s %-12s %s\n" "$kit" "$cur" "$ver" "$what"
  case "$what" in UPDATE*|"(not installed)") TODO="$TODO $kit";; esac
done < "$WORK/latest.txt"
while read -r kit ver need; do printf "  %-24s %-12s %-12s %s\n" "$kit" "$(installed_version "$kit")" "$ver" "needs Flame $need+ (not offered)"; done < "$WORK/blocked.txt"
while read -r kit tag; do echo "  ($kit: the build made for Flame $tag)"; done < "$WORK/tags.txt"
[ -s "$WORK/flame_notes.txt" ] && { echo; sed 's/^/  /' "$WORK/flame_notes.txt"; }
echo

verify_sha256() {   # verify_sha256 <kit> <zip_path>
  local kit="$1" zip="$2" row aname sha_url expected actual
  row=$(awk -v k="$kit" '$1==k {print $2, $3}' "$WORK/sha_urls.txt" 2>/dev/null | head -1)
  if [ -z "$row" ]; then
    if [ "$REQUIRE_SHA256" = 1 ]; then echo "    ERROR: no SHA256SUMS asset published for $kit (--require-sha256)"; return 1; fi
    printf "    WARNING: no SHA256SUMS asset published for %s - skipping checksum verification (pass --require-sha256 to refuse unverified downloads)\n" "$kit"
    return 0
  fi
  aname="${row%% *}"; sha_url="${row#* }"
  curl -fsSL "$sha_url" -o "$WORK/$kit.sha256" || { echo "    ERROR: could not download checksum file $sha_url"; return 1; }
  expected=$("$PY" - "$WORK/$kit.sha256" "$aname" <<'PYEOF'
import os, re, sys
txt = open(sys.argv[1]).read()
target = os.path.basename(sys.argv[2])
lines = [l.strip() for l in txt.splitlines() if l.strip() and not l.strip().startswith("#")]
for l in lines:
    m = re.match(r"^([0-9a-fA-F]{64})\s+\*?(.+)$", l)
    if m and os.path.basename(m.group(2).strip()) == target:
        print(m.group(1).lower()); sys.exit(0)
if len(lines) == 1:
    m = re.match(r"^([0-9a-fA-F]{64})(?:\s|$)", lines[0])
    if m:
        print(m.group(1).lower()); sys.exit(0)
sys.exit(1)
PYEOF
) || { echo "    ERROR: checksum entry for $aname not found in $sha_url"; return 1; }
  if command -v sha256sum >/dev/null 2>&1; then actual=$(sha256sum "$zip" | awk '{print tolower($1)}');
  else actual=$(shasum -a 256 "$zip" | awk '{print tolower($1)}'); fi
  if [ "$actual" != "$expected" ]; then
    echo "    ERROR: SHA-256 mismatch for $aname (expected $expected, got $actual) - aborting!"
    return 1
  fi
  echo "    SHA-256 verified ($aname)"
  return 0
}

install_kit() {   # kit version url
  local kit="$1" ver="$2" url="$3"; local zip="$WORK/$kit-$SUFFIX-$ver.zip" dir
  bold ">>> $kit $ver"
  curl -fL --progress-bar "$url" -o "$zip" || { echo "download failed: $url"; return 1; }
  verify_sha256 "$kit" "$zip" || return 1
  rm -rf "$WORK/$kit"; mkdir -p "$WORK/$kit"; unzip -q "$zip" -d "$WORK/$kit" || { echo "unzip failed"; return 1; }
  dir=$(find "$WORK/$kit" -maxdepth 1 -mindepth 1 -type d | head -1)
  local inst
  if [ "$kit" = FlameHooks ] || [ "$OS" = linux ]; then inst="$dir/install.sh"; else inst=$(find "$dir" -maxdepth 1 -name "Install *.command" | head -1); fi
  if [ "$FORCE" = 0 ] && { [ "$kit" = FlameHooks ] || [ -d "$dir/payload/engine" ]; }; then   # these restart the engine
    local b; if ! b=$(engine_idle); then
      echo "    skipped: the engine is rendering ($(echo "$b" | awk '{s+=$2} END {print s}') job(s)) and this install restarts it."
      echo "    Run the update again when the render has finished (or with --force)."; return 1; fi
  fi
  [ -f "$inst" ] || { echo "no installer in the kit"; return 1; }
  [ -d "$dir/payload/aifx_context" ] && HOOKS_TOUCHED=1        # an engine kit: it copies its own (maybe older) Flame hooks in
  chmod +x "$inst"
  if [ "$YES" = 1 ]; then
    # the installers ask for the engine folder (Return = the default / the one already there), a models folder to search and a
    # Return to close: an empty line answers every one of those with its default
    (cd "$dir" && yes "" | bash "$inst") || { echo "installer reported a problem"; return 1; }
  else
    (cd "$dir" && bash "$inst" < /dev/tty) || { echo "installer reported a problem"; return 1; }
  fi
  if [ "$kit" = FlameHooks ]; then
    if [ -f "$HOOKS_DIR/aifx_autorefresh.py" ]; then record_version "$kit" "$ver"; echo "    Flame hooks $ver installed (in Flame: Python > Rescan Python Hooks)."; return 0; fi
    echo "    the hooks are not in $HOOKS_DIR after the install - check the installer's output"; return 1
  fi
  if [ -d "$PLUGIN_DIR/$kit.ofx.bundle" ]; then record_version "$kit" "$ver"; echo "    $kit $ver installed."; else echo "    $kit: the bundle is not in $PLUGIN_DIR after the install - check the installer's output"; return 1; fi
}
uninstall_kit() {
  local kit="$1"
  if [ "$kit" = FlameHooks ]; then
    if [ -d "$HOOKS_DIR" ]; then sudo rm -rf "$HOOKS_DIR" && echo "    removed $HOOKS_DIR"; else echo "    FlameHooks was not installed"; fi
    record_version "$kit" ""
    return 0
  fi
  local b="$PLUGIN_DIR/$kit.ofx.bundle"
  if [ -d "$b" ]; then sudo rm -rf "$b" && echo "    removed $b"; else echo "    $kit was not installed"; fi
  record_version "$kit" ""
}
sudo_keepalive() { sudo -v || fail "sudo is needed to write to $PLUGIN_DIR"; ( while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) >/dev/null 2>&1 & _HP_KEEPALIVE=$!; }   # [hpkeep] not on the updater's output
check_flame_closed() {
  pgrep -x flame >/dev/null 2>&1 || return 0
  if [ "$ALLOW_RUNNING_FLAME" = 1 ]; then
    echo "  WARNING: Autodesk Flame is running (--allow-running-flame set); continuing anyway."
    export AIFX_ALLOW_RUNNING_FLAME=1
    return 0
  fi
  if [ -t 0 ] && [ "$YES" = 0 ]; then
    echo "  Autodesk Flame is currently running. Replacing or removing loaded plugins while Flame is open can crash Flame."
    while pgrep -x flame >/dev/null 2>&1; do
      read -r -p "  Quit Flame now, then press Return to continue (or Ctrl-C to cancel)... " _wait_fl < /dev/tty || exit 1
    done
    return 0
  fi
  fail "Autodesk Flame is currently running. Quit Flame first and run again (or pass --allow-running-flame; --force only overrides the render guard)."
}

case "$MODE" in
  check) exit 0;;
  uninstall)
    [ -n "$UNINSTALL" ] || fail "--uninstall needs a list of plugins or 'all'"
    check_flame_closed
    sudo_keepalive
    if [ "$UNINSTALL" = all ]; then
      while read -r kit ver url title; do uninstall_kit "$kit"; done < "$WORK/latest.txt"
      for b in "$PLUGIN_DIR"/*Native.ofx.bundle; do [ -d "$b" ] && sudo rm -rf "$b" && echo "    removed $b"; done
      if [ "$OS" = mac ]; then H="/opt/Autodesk/shared/python/aifx_context"; else H="/opt/Autodesk/shared/python/aifx_context"; fi
      [ -d "$H" ] && sudo rm -rf "$H" && echo "    removed the Flame hook $H"
    else
      for kit in $(echo "$UNINSTALL" | tr ',' ' '); do
        real=$(awk -v k="$kit" 'tolower($1)==tolower(k) || tolower($1)==tolower(k)"native" || (tolower(k)=="hooks" && $1=="FlameHooks") {print $1}' "$WORK/latest.txt" | head -1)
        [ -n "$real" ] || { echo "    unknown plugin: $kit"; continue; }
        uninstall_kit "$real"
      done
    fi
    if [ "$PURGE" = 1 ]; then
      ROOT=$(cat "$PLUGIN_DIR"/*.ofx.bundle/Contents/Resources/engine_root.txt 2>/dev/null | head -1); ROOT="${ROOT:-$ENGINE_DEFAULT}"
      if [ -d "$ROOT" ]; then
        REAL_ROOT=$("$PY" - "$ROOT" <<'PYEOF'
import os, sys
p = os.path.realpath(os.path.expanduser(sys.argv[1]))
home = os.path.realpath(os.path.expanduser("~"))
bad = {os.path.realpath(x) for x in ("/", home, "/opt", "/usr", "/Users", "/Users/Shared", "/Volumes", "/tmp", "/var", "/etc", "/Library")}
if p in bad or os.path.ismount(p) or (p.startswith("/Volumes/") and p.count("/") == 2):
    sys.exit(2)
if not (os.path.isfile(os.path.join(p, ".aifx_engine_installed")) and os.path.isfile(os.path.join(p, "engine", "engine_server.py")) and os.path.exists(os.path.join(p, "venv", "bin", "python"))):
    sys.exit(3)
print(p)
PYEOF
) || { echo "    purge skipped: $ROOT is not a verified installer-created engine folder (missing .aifx_engine_installed marker)."; REAL_ROOT=""; }
        if [ -n "$REAL_ROOT" ]; then
          if [ "$FORCE" = 0 ] && ! engine_idle >/dev/null; then
            echo "    purge skipped: the engine is currently rendering (wait or pass --force)."
          else
            echo; bold "This removes the shared engine AND every downloaded model in $REAL_ROOT ($(du -sh "$REAL_ROOT" 2>/dev/null | cut -f1))."
            read -r -p "Type DELETE to confirm: " ans < /dev/tty
            if [ "$ans" = DELETE ]; then
              rm -rf "$REAL_ROOT" 2>/dev/null; if [ -d "$REAL_ROOT" ] && [ -z "$(ls -A "$REAL_ROOT" 2>/dev/null)" ]; then rmdir "$REAL_ROOT" 2>/dev/null || sudo rm -d "$REAL_ROOT" 2>/dev/null; fi   # [rmroot] /opt is root's on Linux; rm -d: empty only
              if [ -e "$REAL_ROOT" ]; then echo "    could not remove all of $REAL_ROOT (delete what is left manually if desired)"; else echo "    removed $REAL_ROOT"; fi
            fi
          fi
        fi
      fi
    fi
    echo; bold "Done. Restart Flame."; exit 0;;
  all) SEL="$TODO";;
  only) SEL=""; for kit in $(echo "$ONLY" | tr ',' ' '); do real=$(awk -v k="$kit" 'tolower($1)==tolower(k) || tolower($1)==tolower(k)"native" || (tolower(k)=="hooks" && $1=="FlameHooks") {print $1}' "$WORK/latest.txt" | head -1); [ -n "$real" ] && SEL="$SEL $real" || echo "unknown plugin: $kit"; done;;
  menu)
    echo "  1) install / update everything that is new or missing"
    echo "  2) update only what is already installed"
    echo "  3) choose plugins"
    echo "  4) uninstall plugins"
    echo "  5) quit"
    read -r -p "> " ans < /dev/tty
    case "$ans" in
      1) SEL="$TODO";;
      2) SEL=""; for kit in $TODO; do [ "$(installed_version "$kit")" != "-" ] && SEL="$SEL $kit"; done;;
      3) read -r -p "plugins (names, comma separated, e.g. lensblur,faceuv): " ONLY < /dev/tty; SEL=""; for kit in $(echo "$ONLY" | tr ',' ' '); do real=$(awk -v k="$kit" 'tolower($1)==tolower(k) || tolower($1)==tolower(k)"native" || (tolower(k)=="hooks" && $1=="FlameHooks") {print $1}' "$WORK/latest.txt" | head -1); [ -n "$real" ] && SEL="$SEL $real" || echo "unknown plugin: $kit"; done;;
      4) read -r -p "plugins to remove (comma separated, or all): " U < /dev/tty; exec bash "$0" --uninstall "$U";;
      *) exit 0;;
    esac
    [ "$YES" = 1 ] || { read -r -p "Answer the installers' questions with their defaults automatically? [Y/n] " a < /dev/tty; [ "$a" = n ] || [ "$a" = N ] || YES=1; };;
esac
[ -n "${SEL// /}" ] || { bold "Nothing to do - everything is up to date."; exit 0; }
case " $SEL " in *" MatteLTXNative "*) SEL="MatteLTXNative $(echo "$SEL" | tr ' ' '\n' | grep -v '^MatteLTXNative$' | tr '\n' ' ')";; esac   # first: it brings the engine the other engine kits need
case " $SEL " in *" FlameHooks "*) SEL="$(echo "$SEL" | tr ' ' '\n' | grep -v '^FlameHooks$' | tr '\n' ' ') FlameHooks";; esac   # last: the engine kits carry hooks of their own
echo; bold "Installing:$SEL"; echo
check_flame_closed
sudo_keepalive
OK=""; BAD=""
for kit in $SEL; do
  line=$(awk -v k="$kit" '$1==k' "$WORK/latest.txt"); set -- $line
  if install_kit "$1" "$2" "$3"; then OK="$OK $kit"; else BAD="$BAD $kit"; fi
  echo
done
# the engine kits copy the Flame hooks they were built with: put the current hooks kit back on top
case " $OK $BAD " in *" FlameHooks "*) ;; *)
  line=$(awk '$1=="FlameHooks"' "$WORK/latest.txt")
  if [ "${HOOKS_TOUCHED:-0}" = 1 ] && [ -n "$line" ]; then
    set -- $line; bold "The engine kits brought their own copy of the Flame hooks - reinstalling the current hooks ($2) on top"
    if install_kit "$1" "$2" "$3"; then OK="$OK FlameHooks"; else BAD="$BAD FlameHooks"; fi; echo
  fi;;
esac
bold "Installed / updated:${OK:- none}"; [ -n "$BAD" ] && printf "\033[31mFailed:%s\033[0m\n" "$BAD"
bold "Restart Flame to load the new versions."
[ -z "$BAD" ]                                   # the exit status says whether everything went in (Higgins Post Updates reads it)
