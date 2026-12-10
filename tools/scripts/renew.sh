#!/bin/bash
# Keeps the phone app opening with a free Apple Account: rebuilds and reinstalls it before its 7-day
# provisioning profile runs out. Only the phone app; the running Mac host is left alone.
#   tools/scripts/renew.sh              renew if less than 2 days are left (what the scheduled job runs)
#   tools/scripts/renew.sh --force      renew now
#   tools/scripts/renew.sh --install    check at 10:00 and 20:00 every day (a LaunchAgent; a Mac that was asleep
#                                       checks when it wakes). CLAMSHELL_DEVICE=<name or UDID> picks the phone.
#   tools/scripts/renew.sh --uninstall  stop checking
#   tools/scripts/renew.sh --status     when the app expires and whether the check is installed
# It builds the release tag matching the Mac host in /Applications (v<version>), or this checkout's last
# commit if there is no such tag, in a separate copy: uncommitted work is never installed. The phone has to
# be on the same Wi-Fi (or USB) and paired with this Mac; if it isn't, the next check tries again, and a
# notification says so. Log: ~/Library/Logs/Clamshell/renew.log
# --install copies this script and release.sh to ~/Library/Application Support/Clamshell/renew and runs them
# from there, so checking out a branch without them (or an older release.sh) doesn't break the check.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="${CLAMSHELL_ROOT:-$(cd "$HERE/../.." && pwd)}"
RELEASE="$HERE/release.sh"               # next to this script: in the repo, or the installed copy
SUPPORT="$HOME/Library/Application Support/Clamshell/renew"
LABEL="dev.clamshell.renew"
AGENT="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG_DIR="$HOME/Library/Logs/Clamshell"; LOG="$LOG_DIR/renew.log"
CACHE="$HOME/Library/Caches/Clamshell/renew"
STATE="$CACHE/phone-expires"            # the expiry of the profile last installed on the phone (ISO 8601, UTC)
PROFILES="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
RENEW_HOURS="${CLAMSHELL_RENEW_HOURS:-48}"
LOCAL="$ROOT/mac-host/Config/Local.xcconfig"
mkdir -p "$LOG_DIR" "$CACHE"

say() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }
notify() { osascript -e "display notification \"$1\" with title \"Clamshell\"" >/dev/null 2>&1 || true; }
setting() { sed -n "s/^ *$1 *= *\([A-Za-z0-9.-]*\).*/\1/p" "$LOCAL" 2>/dev/null | tail -1; }

TEAM=$(setting DEVELOPMENT_TEAM); PREFIX=$(setting CLAMSHELL_BUNDLE_PREFIX)
[[ -n "$TEAM" && -n "$PREFIX" ]] || { say "no signing config in $LOCAL: run tools/scripts/configure.sh"; exit 1; }

# Xcode's downloaded profiles for the app and its widget: "<path>\t<expiry ISO>" per profile.
profiles() {
    [[ -d "$PROFILES" ]] || return 0
    for p in "$PROFILES"/*.mobileprovision; do
        [[ -f "$p" ]] || continue
        security cms -D -i "$p" 2>/dev/null | python3 -c 'import plistlib,sys
d=plistlib.loads(sys.stdin.buffer.read())
ids={sys.argv[2]+"."+sys.argv[3]+".client", sys.argv[2]+"."+sys.argv[3]+".client.widget"}
if d.get("Entitlements",{}).get("application-identifier") in ids:
    print(sys.argv[1]+"\t"+d["ExpirationDate"].strftime("%Y-%m-%dT%H:%M:%SZ"))' "$p" "$TEAM" "$PREFIX"
    done
}
# Hours from now until an ISO 8601 UTC date (negative once it's past).
hours_left() { python3 -c 'import sys,datetime as t
e=t.datetime.strptime(sys.argv[1],"%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=t.timezone.utc)
print(int((e-t.datetime.now(t.timezone.utc)).total_seconds()//3600))' "$1"; }
local_time() { python3 -c 'import sys,datetime as t
e=t.datetime.strptime(sys.argv[1],"%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=t.timezone.utc).astimezone()
print(e.strftime("%a %-d %b %H:%M"))' "$1" 2>/dev/null || echo "$1 UTC"; }
# What's on the phone: the last renewal's record, else the newest profile Xcode has (a manual release.sh).
expires() {
    if [[ -s "$STATE" ]]; then cat "$STATE"; return; fi
    profiles | cut -f2 | sort | tail -1
}

pick_device() {
    [[ -n "${CLAMSHELL_DEVICE:-}" ]] && { echo "$CLAMSHELL_DEVICE"; return; }
    local j="$CACHE/devices.json"
    xcrun devicectl --timeout 20 list devices --json-output "$j" >/dev/null 2>&1 || return 0
    python3 -c 'import json,sys
d=json.load(open(sys.argv[1]))["result"]["devices"]
ok=[x for x in d if x.get("connectionProperties",{}).get("pairingState")=="paired"
    and x["hardwareProperties"].get("reality","physical")=="physical"
    and x["hardwareProperties"].get("deviceType")=="iPhone"]
ok.sort(key=lambda x: x["hardwareProperties"].get("productType")!="iPhone19,4")   # an iPhone Duo first
print(ok[0]["hardwareProperties"]["udid"] if ok else "")' "$j"
    rm -f "$j"
}

install_agent() {
    local device; device=$(pick_device)
    [[ -n "$device" ]] || { echo "No paired iPhone found: connect it once, or set CLAMSHELL_DEVICE=<name or UDID>."; exit 1; }
    [[ -f "$RELEASE" ]] || { echo "release.sh isn't next to renew.sh ($RELEASE)"; exit 1; }
    mkdir -p "$(dirname "$AGENT")" "$SUPPORT"
    if [[ "$HERE" != "$SUPPORT" ]]; then
        cp "$HERE/renew.sh" "$SUPPORT/renew.sh"; cp "$RELEASE" "$SUPPORT/release.sh"
        chmod +x "$SUPPORT/renew.sh" "$SUPPORT/release.sh"
    fi
    cat >"$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>$LABEL</string>
    <key>ProgramArguments</key>
    <array><string>/bin/bash</string><string>$SUPPORT/renew.sh</string></array>
    <key>EnvironmentVariables</key>
    <dict>
        <key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
        <key>CLAMSHELL_DEVICE</key><string>$device</string>
        <key>CLAMSHELL_ROOT</key><string>$ROOT</string>
    </dict>
    <key>StartCalendarInterval</key>
    <array>
        <dict><key>Hour</key><integer>10</integer><key>Minute</key><integer>0</integer></dict>
        <dict><key>Hour</key><integer>20</integer><key>Minute</key><integer>0</integer></dict>
    </array>
    <key>StandardOutPath</key><string>$LOG</string>
    <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
PLIST
    launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
    launchctl bootstrap "gui/$(id -u)" "$AGENT" || { echo "launchctl couldn't load $AGENT"; exit 1; }
    [[ -s "$STATE" ]] || { local e; e=$(expires); [[ -n "$e" ]] && echo "$e" >"$STATE"; }
    echo "Checking at 10:00 and 20:00 for phone $device; renews when less than $RENEW_HOURS h are left."
    echo "Now expires: $(local_time "$(expires)"). Log: $LOG"
}

case "${1:-}" in
    --install) install_agent; exit 0 ;;
    --uninstall)
        launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
        rm -f "$AGENT"; rm -rf "$SUPPORT"; echo "Stopped: the phone app is no longer renewed automatically."; exit 0 ;;
    --status)
        e=$(expires)
        [[ -n "$e" ]] && echo "phone app expires: $(local_time "$e") ($(hours_left "$e") h left)" || echo "phone app expiry: unknown"
        if launchctl print "gui/$(id -u)/$LABEL" >/dev/null 2>&1; then echo "automatic renewal: on ($AGENT)"
        else echo "automatic renewal: off (tools/scripts/renew.sh --install)"; fi
        exit 0 ;;
    --force|"") ;;
    *) echo "unknown option: $1 (use --force, --install, --uninstall, --status)"; exit 2 ;;
esac

# One run at a time (a check fired while a manual one is still building).
LOCK="$CACHE/lock"
mkdir "$LOCK" 2>/dev/null || { say "another renewal is running"; exit 0; }
trap 'rmdir "$LOCK" 2>/dev/null' EXIT

E=$(expires)
if [[ "${1:-}" != "--force" && -n "$E" ]]; then
    LEFT=$(hours_left "$E")
    if (( LEFT > RENEW_HOURS )); then say "expires $E, $LEFT h left: nothing to do"; exit 0; fi
fi
say "renewing (profile expires ${E:-unknown})"

# Which code: the release the Mac host is running, else this checkout's last commit.
HOST_VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' /Applications/ClamshellHost.app/Contents/Info.plist 2>/dev/null || true)
REF=HEAD
if [[ -n "$HOST_VERSION" ]] && git -C "$ROOT" rev-parse -q --verify "refs/tags/v$HOST_VERSION" >/dev/null; then REF="v$HOST_VERSION"; fi
SRC="$CACHE/src"
git -C "$ROOT" worktree remove --force "$SRC" >/dev/null 2>&1; rm -rf "$SRC"; git -C "$ROOT" worktree prune
git -C "$ROOT" worktree add --detach "$SRC" "$REF" >/dev/null 2>&1 || { say "couldn't check out $REF"; notify "Couldn't renew the phone app: see renew.log"; exit 1; }
cleanup_src() { git -C "$ROOT" worktree remove --force "$SRC" >/dev/null 2>&1; rm -rf "$SRC"; }
cp "$LOCAL" "$SRC/mac-host/Config/"
# The release.sh next to this script: older tags' copies have no --phone-only and would restart the Mac host.
cp "$RELEASE" "$SRC/tools/scripts/release.sh"
say "building $REF ($(git -C "$SRC" rev-parse --short HEAD))"

# Xcode reuses a profile until it expires; set ours aside so it downloads a fresh 7-day one.
OLD="$CACHE/old-profiles"; rm -rf "$OLD"; mkdir -p "$OLD"
profiles | cut -f1 | while IFS= read -r p; do mv "$p" "$OLD/"; done

OUT=$("$SRC/tools/scripts/release.sh" --phone-only 2>&1); echo "$OUT"
NEW=$(sed -n 's/^provisioning profile expires: \([0-9T:Z-]*\).*/\1/p' <<<"$OUT" | tail -1)
if grep -q '^installed on ' <<<"$OUT" && [[ -n "$NEW" ]]; then
    echo "$NEW" >"$STATE"; rm -rf "$OLD"; cleanup_src
    say "renewed: the phone app opens until $(local_time "$NEW")"
    notify "Phone app renewed until $(local_time "$NEW")."
    exit 0
fi
# Failed: put the old profiles back where no new one replaced them, and try again at the next check.
for p in "$OLD"/*.mobileprovision; do [[ -f "$p" && ! -e "$PROFILES/$(basename "$p")" ]] && mv "$p" "$PROFILES/"; done
cp "$SRC/dist/build.log" "$LOG_DIR/renew-build.log" 2>/dev/null; cleanup_src
if grep -q 'no iPhone connected\|install failed' <<<"$OUT"; then
    say "the phone wasn't reachable; next check tries again"
    notify "Couldn't reach the phone to renew Clamshell (expires $(local_time "${E:-?}")). Unlock it on the same Wi-Fi."
else
    say "build failed, see $LOG_DIR/renew-build.log"
    notify "Couldn't renew the phone app: the build failed (renew-build.log)."
fi
exit 1
