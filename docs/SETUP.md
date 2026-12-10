# Setup

This takes you from a fresh Mac to your Mac's screen on your iPhone. It assumes nothing is installed except
macOS. You build both apps yourself and sign them with your own Apple account; nothing goes through a
third-party service. Allow about 30 minutes the first time, most of it Xcode downloading.

For everyday use once it's running, see [USAGE.md](USAGE.md). To work on the code, see
[DEVELOPMENT.md](DEVELOPMENT.md).

**Tested with:** MacBook Pro M5 on macOS 27.2, Xcode 27.2 (Swift 6.4), iPhone Duo on iOS 27.

Don't want to build? [Install without building](#install-without-building) uses the prebuilt downloads
instead. Building it yourself (§0–§3) is still the better setup.

## Install without building

Every [release](https://github.com/Ibrahimogod/Clamshell/releases) has prebuilt apps, built by GitHub
Actions from the tagged source (`.github/workflows/release.yml`, `tools/scripts/package.sh`):

| File | What |
|---|---|
| `Clamshell.ipa` | The iPhone app, **unsigned**. AltStore or SideStore signs it with your own Apple Account when installing. |
| `ClamshellHost.zip` | The Mac host, **ad-hoc signed and not notarized**. |
| `SHA256SUMS.txt` | Checksums: `shasum -a 256 -c SHA256SUMS.txt` in the download folder. |

Nobody pays Apple for this project, and that has costs: macOS warns before the first launch, the phone app has
to be re-signed every 7 days, and the Mac asks for its permissions again after every update. Building it
yourself with your own Apple Account (§0–§3) avoids the last one. Use the same version on both sides.

### iPhone: AltStore or SideStore

1. Install [AltStore](https://altstore.io) (Classic, with AltServer on a Mac or PC) or
   [SideStore](https://sidestore.io), following their guide, and sign it in with your Apple Account. A free
   account is enough. Turn on Settings › Privacy & Security › **Developer Mode** on the phone if it asks.
2. On the phone, download `Clamshell.ipa` from the release page in Safari.
3. In AltStore or SideStore: **My Apps › +**, pick `Clamshell.ipa` from Downloads. It signs the app with your
   account and installs it. Then continue at [§5](#5-first-run-on-the-phone), step 2.

With a **free** Apple Account:
- **The app stops opening after 7 days** unless it's refreshed. AltStore or SideStore does that (**Refresh
  All**, or in the background): AltStore Classic needs AltServer running on a computer on the same Wi-Fi,
  SideStore refreshes on the phone itself. Clamshell's own expiry warnings (§7) still work.
- **3 sideloaded apps at once**, and AltStore or SideStore is one of them.
- **10 App IDs per 7 days.** Clamshell uses two: the app and its widget extension (the widget and the
  Control Center control). If you're out of App IDs, AltStore offers to install without the extension:
  Clamshell works the same, without the widget.

A paid Developer Program account lifts the 7-day and 3-app limits.

### Mac

1. Download `ClamshellHost.zip`, double-click it, and drag **ClamshellHost** into /Applications.
2. Open it. macOS says it can't check the app for malicious software (it isn't notarized): click **Done**.
   Then open System Settings › Privacy & Security, scroll down to "ClamshellHost was blocked…" and click
   **Open Anyway**, then confirm with your password. You do this once per download.
3. Continue at [§4](#4-first-run-on-the-mac).

The download's bundle ID prefix is `dev.clamshell.local`: where these docs say `<your prefix>.host`, use
`dev.clamshell.local.host`, for example
`defaults write dev.clamshell.local.host udpPort -int 443` (§6).

**After every update** (quit the host, replace the app in /Applications, Open Anyway again): an ad-hoc
signature has no team behind it, so every build is a new app to macOS. In System Settings › Privacy &
Security, remove ClamshellHost with − from **Screen & System Audio Recording** and **Accessibility** (Device
Control on macOS 27), then grant both again from the host's menu (§4). The Keychain may also ask once
whether ClamshellHost may use its saved keys (its identity and pairings): click **Always Allow**.

The microphone driver (§4, step 7) installs from the app in /Applications with
`tools/scripts/install-microphone.sh`, which is in the source: clone the repository to run it, no build needed.

## 0. What you need

- A Mac on **macOS 26 or later**, and an iPhone on **iOS 26 or later**. An iPhone Duo gets the fold-aware
  layouts; any other iPhone works with the laptop (portrait) and flat (landscape) layouts.
- An **Apple Account**. A free one works; see §7 for what a paid Developer Program membership changes.
- A USB-C cable for the first install on the phone.

## 1. Prepare the Mac and the phone (once)

1. **Xcode 27.1 or later** from the App Store. Open it once, accept the licence and let it install its
   components, including the iOS platform when it offers.
2. **Sign in to Xcode** with your Apple Account: Xcode › Settings › Accounts › +. Select your team (a free
   account shows "(Personal Team)"), click **Manage Certificates…**, then **+ › Apple Development**.
3. **Homebrew** (https://brew.sh), then:
   ```bash
   brew install xcodegen
   ```
   `xcodegen` creates the Xcode projects from each app's `project.yml`.
4. **On the iPhone:** connect it to the Mac with the cable, unlock it and tap **Trust**. Then turn on
   Settings › Privacy & Security › **Developer Mode** (the phone restarts; confirm afterwards). If Developer
   Mode isn't listed, open Xcode › Window › Devices and Simulators with the phone connected once, and it appears.

## 2. Your signing config (once)

From the repository folder:

```bash
tools/scripts/configure.sh
```

It finds your team ID from the Apple Development certificate you just made and writes
`mac-host/Config/Local.xcconfig`, which both apps build with (gitignored). The apps get the bundle IDs
`dev.<your user name>.clamshell.host`, `.client` and `.client.widget` (the phone's widget). To choose them
yourself, or if you have several teams:

```bash
tools/scripts/configure.sh <TEAM_ID> com.yourname.clamshell
```

(Your team ID is also at developer.apple.com › Account › Membership details. If Xcode later says a bundle ID
"is not available", someone else has it: run `configure.sh --force <TEAM_ID> <another prefix>`. A free Apple
Account can register at most 10 App IDs in 7 days, and Clamshell uses three, so avoid changing the prefix
again and again.)

> **Why a team and not ad-hoc signing:** with an ad-hoc signature every build is a new app to macOS, so the
> Screen Recording and Accessibility grants stop applying and the Keychain asks again on each launch. With
> your team, grants survive rebuilds.

## 3. Build and install

Keep the phone connected (or on the same Wi-Fi as the Mac) and unlocked, then:

```bash
tools/scripts/release.sh
```

It checks the tools and your config first and tells you what's missing. Then it:
- builds the **Mac host** (Release), installs it as `/Applications/ClamshellHost.app` and starts it (a zip
  is also left in `dist/`);
- builds the **iPhone app** (Release) and installs it on the connected phone. With several phones,
  `CLAMSHELL_DEVICE=<name or UDID> tools/scripts/release.sh` picks one;
- `--no-install` only builds.

The full build log is `dist/build.log`. The first build takes a few minutes; later ones are faster.

## 4. First run on the Mac

The host is a menu-bar app (no Dock icon): look for the laptop symbol at the top right of the screen and
click it for the menu.

1. **Local Network:** click **Allow** if macOS asks.
2. **Screen Recording:** click **Allow Screen Recording…** in the menu, then in System Settings › Privacy &
   Security › **Screen & System Audio Recording** turn **ClamshellHost** on. Quit the host (menu › **Quit
   Clamshell Host**) and open it again from /Applications: macOS applies the grant only to a new process.
3. **Keyboard & mouse:** click **Allow keyboard & mouse control…**, then turn **ClamshellHost** on in
   System Settings › Privacy & Security › **Accessibility** (called **Device Control** on macOS 27). Until
   then the phone shows the picture but its keys and trackpad do nothing. The same grant lets the host
   turn this Mac's own keyboard and trackpad off during a session, if you choose that in the menu.
4. **Privacy screen:** by default the Mac's displays go black while a phone uses it from away (the phone
   still sees the real screen). Choose **Always** or **Never** under **Hide this Mac's screen during a
   session** in the menu. Nothing to grant: it uses the Screen Recording permission from step 2.
5. **Notifications:** allow them to get a notice whenever a phone connects.
6. **Open at login** in the menu, if you want the host always running.
7. **The phone's microphone (optional):** to use the phone as the Mac's microphone, install the Clamshell
   Microphone driver. It goes into `/Library/Audio/Plug-Ins/HAL`, which needs your password, so run it
   yourself in Terminal:

   ```bash
   tools/scripts/install-microphone.sh
   ```

   Sound on the Mac stops for a second while Core Audio restarts. Then **Clamshell Microphone** is listed in
   System Settings › Sound › Input, and the host menu says it's installed. Run it again after updating if the
   changelog says the driver changed. `tools/scripts/test-microphone-driver.sh` checks the built driver
   without installing it.

If you rebuild later and a menu item asks for a permission again, remove the old ClamshellHost entry in that
System Settings list with − and add the new one.

## 5. First run on the phone

1. Open **Clamshell**. If iOS says **Untrusted Developer** (free accounts), go to Settings › General ›
   **VPN & Device Management**, tap your Apple Account under Developer App and tap **Trust**.
2. **Local Network:** tap **Allow** (the app finds the Mac with Bonjour).
3. **Pair** (once, at home, with the phone on the same Wi-Fi as the Mac):
   - on the Mac, menu › **Pair new iPhone…** and confirm with your password or Touch ID. A window shows a QR
     code and a 16-character code for 120 s;
   - on the phone, tap **Scan the Mac's pairing code** (or type the code);
   - both screens show 6 digits. If they match, click **Pair** on the Mac.

   Pairing only works from your own network, nothing goes through a server, and up to 8 phones can pair.
4. Tap your Mac under **Macs on this network**. Within about a second the phone shows the Mac's screen.

By default the phone shows the Mac's own screen. The menu switch **Show this Mac's own screen** turns that
off and gives the phone its own screen, sized for it (it appears in System Settings › Displays as
"Clamshell"; drag windows onto it). See [USAGE.md](USAGE.md) for the layouts, keyboard and settings.

## 6. Away from home

On another network the phone can't find the Mac with Bonjour, so it connects to your home's public address
through a port forward on your router. It races two paths: UDP (fast) and TLS + WebSocket on TCP 443 (gets
through networks that only allow web traffic), and uses whichever answers first.

1. **Fix the Mac's UDP port** (otherwise it's random at each launch), then quit and reopen the host:
   ```bash
   defaults write <your prefix>.host udpPort -int 443
   ```
2. **Open the ports on the router.** Either way, keep the router's own **remote management off** (it would
   otherwise want port 443).
   - **Automatically (UPnP, the default):** turn UPnP on in the router (TP-Link Archer: Advanced › NAT
     Forwarding › UPnP). The Mac asks the router for UDP 443 and TCP 443 itself, renews that every 30
     minutes, follows its own address when that changes, and checks once a minute that the router still
     has them (a router restart wipes them). The **Port forwarding** line in **Home
     address…** says what's open. Delete any forwards for these ports you made by hand earlier (Virtual
     Servers): on the Archer they win over the Mac's and stay on the old address. The catch: with UPnP on, any device on your network can open ports
     without a password (ADR-0005, amendment 2).
   - **By hand:** switch **Open the ports on the router automatically** off in **Home address…**, turn UPnP
     off in the router, give the Mac a fixed LAN address (a DHCP reservation), and forward UDP 443 and TCP
     443 to it (Archer: Advanced › NAT Forwarding › Virtual Servers). On the Mac, set the network's
     **Private Wi-Fi address** to **Fixed** (System Settings › Wi-Fi › Details…), or the reservation stops
     matching when macOS picks a new one.
3. **The public address and a name for it** (menu › **Home address…**):
   - **The public address** comes from the router over UPnP, once a minute (no router password). The
     window shows it as `Router (UPnP): <address>`; if UPnP is off in the router it says so.
   - **DuckDNS name (recommended, free):** so the phone still finds the Mac after the address changes.
     1. Go to [duckdns.org](https://www.duckdns.org) and sign in (Google, GitHub, Reddit or X).
     2. Under **domains**, type a name (e.g. `myhome`) and **add domain**.
     3. Copy the **token** shown at the top of the page.
     4. In **Home address…**, type the name (`myhome` or `myhome.duckdns.org`) and paste the token, then
        **Save**. The status line says `DuckDNS: myhome.duckdns.org → <address>` once the name points home.
     DuckDNS learns your home's address and nothing else; the token stays in the Keychain. (Own a domain
     hosted at deSEC? Type that name and a deSEC token instead.)
   - Every change shows a notification on the Mac, and the menu shows how often it changed in 30 days.
   - No router access at all? Type the address (or a DNS name you own) in the pairing window's
     **Away-from-home address** field.
   - If the address starts with 100.64–100.127, your ISP uses carrier-grade NAT and nothing can reach your
     Mac from outside without a relay server, which this project deliberately doesn't use.
4. The phone learns the address (or the DuckDNS name) when it pairs and again at every session, and fills
   **Away from home** itself. Phones paired before you set up the name pick it up at their next session; you can also type the name or address there yourself (the port can be left out: UDP 443). On the phone, **Check connection** tries each path
   on its own and shows which answer.

Away from home the Mac sends a lighter stream (at most 1600 px wide, 60 Hz, starting at 3 Mbit/s and adapting
to the connection), and switches back to full quality when the phone is home again. The menu shows
"· internet" while it's on.

**Testing it:** unplug the phone's cable and turn off the phone's Wi-Fi Auto-Join for your home network
(Settings › Wi-Fi › ⓘ). Otherwise the phone quietly uses the cable or the home Wi-Fi instead, which is
always preferred. The host log's `streaming to` line shows `· internet · udp` when it really went out and back.

## 7. Updating, and the 7-day limit

Installed the prebuilt downloads? Get the new release and follow
[After every update](#mac) on the Mac; AltStore or SideStore updates the phone app from the new `.ipa`.
Built it yourself? Pull the new code and run the same script; pairings and settings are kept:

```bash
git pull && tools/scripts/release.sh
```

With a **free** Apple Account the phone app's provisioning profile lasts **7 days**. The script prints when it
expires, and after that the app won't open until you run the script again. The app warns 3 days ahead and
sends a reminder the day before, and the Mac's menu shows the date for each phone. A paid Apple Developer Program
membership makes it a year, and also allows Developer ID signing and notarization, which you need only to
give the Mac app to other people (see [app-store.md](app-store.md)).

**Renew it automatically.** With the phone connected once (USB or the same Wi-Fi), run:

```bash
tools/scripts/renew.sh --install
```

A LaunchAgent then checks at 10:00 and 20:00 (a Mac that was asleep checks when it wakes). With less than
2 days left it rebuilds the phone app and reinstalls it over Wi-Fi, leaving the Mac host running. It builds
the release tag of the Mac host you have installed (`v<version>`), or this checkout's last commit if that tag
doesn't exist, in a separate copy, so uncommitted work never reaches the phone. A notification says when it
renewed, or that the phone wasn't reachable (unlocked, on the same Wi-Fi) and it tries again at the next
check. `--status` shows the expiry, `--force` renews now, and `--uninstall` stops it. If you have more than
one phone, put `CLAMSHELL_DEVICE=<name or UDID>` in front of `--install`. `--install` keeps its own copy
of the scripts in `~/Library/Application Support/Clamshell/renew`, so switching branches doesn't break it; run
it again after pulling a new version of them. Log: `~/Library/Logs/Clamshell/renew.log`.

## 8. Uninstalling

- **Phone:** delete the Clamshell app.
- **Mac:** menu › turn **Open at login** off, **Quit Clamshell Host**, then delete
  `/Applications/ClamshellHost.app`. Remove ClamshellHost from System Settings › Privacy & Security (Screen
  & System Audio Recording, Accessibility / Device Control). The host's identity and pairings are in the
  login Keychain under `dev.clamshell.host` (Keychain Access › search "clamshell"); its settings are
  `defaults delete <your prefix>.host`; its log is `~/Library/Logs/Clamshell`. If you installed the
  microphone driver: `tools/scripts/install-microphone.sh --uninstall`.

## 9. Troubleshooting

| Problem | Fix |
|---|---|
| `release.sh` stops with ✗ | It says what's missing (Xcode, xcodegen, signing config). Fix that and run it again. |
| "No profiles for … were found" / "No Account for Team" | Sign in to Xcode › Settings › Accounts with the account that owns the team in `Local.xcconfig`. With a free account, connect the phone once before the first build so Xcode can register it. |
| "… is not available" (bundle ID) | Someone else registered it: `tools/scripts/configure.sh --force <TEAM_ID> <another prefix>`. |
| "no iPhone connected" | Unlock the phone, connect the cable, tap Trust, and check Developer Mode is on. Then run the script again. |
| "Untrusted Developer" on the phone | Settings › General › VPN & Device Management › your account › Trust. |
| The app won't open after a week | The free provisioning profile expired: run `tools/scripts/release.sh` again, and `tools/scripts/renew.sh --install` so it's renewed automatically (§7). |
| Phone can't find the Mac | Same Wi-Fi on both (not a guest network, no client isolation)? Host running? Local Network allowed on the phone (Settings › Privacy & Security › Local Network) and on the Mac? |
| "Could not connect" | Paired with this Mac? After **Revoke** on the Mac, or reinstalling the app, pair again. |
| Black screen, menu says "Screen Recording permission is needed" | §4 step 2, then quit and reopen the host. |
| Keys and trackpad do nothing, phone shows a banner | §4 step 3. Also, using the Mac's own keyboard or trackpad pauses the phone for 3 s. |
| "This phone's key could not be read from the Keychain" | The app was built without your team: check `mac-host/Config/Local.xcconfig`. |
| Away from home doesn't connect | Port forwards (§6), the address in **Away from home**, and **Check connection** on the phone. CGNAT (a 100.64–100.127 address) can't work. |
| Away from home stopped right after a router restart | Wait about two minutes: the router has to come back online, the Mac reopens its forwards within a minute, and DuckDNS points at the new address (60 s TTL). **Home address…** shows each step. |
| Only UDP or only TCP works away from home | Fine: the phone uses whichever answers. If UDP never answers, check the port is 443 (§6 step 1); some mobile networks drop other UDP ports. |
| At home the phone goes through the public address (host log: `streaming to … udp <your public address>`, not a 192.168… or fe80… one) | Bonjour isn't crossing your Wi-Fi: turn off client/AP isolation and keep both on the main network, not a guest one. A router restart sometimes fixes it. |
| Text soft while scrolling, sharp a moment later | Expected: the refinement pass sharpens the picture once it's still. |
| "Maximum App ID limit reached" (free account) | 10 new App IDs per 7 days: wait, or keep the prefix you already used. |
| Clamshell Microphone missing from Sound › Input | Run `tools/scripts/install-microphone.sh` (§4 step 6); if still missing, log out and back in. |
| The phone's mic is silent in an app | The app's input must be **Clamshell Microphone**, and the mic button in the phone's bar must be on. |
| "Send to iPhone with Clamshell" missing from Services | Log out and back in once after installing the host, or run `/System/Library/CoreServices/pbs -update`. |

**Logs.** The host writes `~/Library/Logs/Clamshell/host.log`. Every 10 s while streaming it adds a
`stats:` line (fps, bitrate, encode time, drops), a `path:` line (what the phone received and lost, delay,
round trip) and an `input:` line (touches received and applied, or dropped because someone used the Mac).
On the phone, the gauge button in the bar shows the same numbers live. For the phone's own log, see
[DEVELOPMENT.md](DEVELOPMENT.md#logs).
