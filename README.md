# anim-boot-sync

Sync **boot animations** from the Decky plugin **[SDH-AnimationChanger](https://github.com/TheLogicMaster/SDH-AnimationChanger)** into the Steam Deck’s **default boot animation selector** so you can use the **stock Shuffle on Wake** feature with your custom animations.

> ⚠️ **Important:** In AnimationChanger, set your boot animation to **Default**. SteamOS will then use the symlinked files that this tool provides.

---

## How it works
- Watches AnimationChanger’s `config.json` and symlinks **boot** animations into Steam’s overrides folder.
- Shows them in SteamOS’s built-in animation picker and enables Shuffle on Wake.
- Runs in Desktop Mode **and** reliably in Game Mode (via `loginctl enable-linger`).

---

## Install

1. **Clone this repo (Desktop Mode → Konsole):**
   ~~~bash
   git clone https://github.com/<your-username>/anim-boot-sync.git
   cd anim-boot-sync
   ~~~

2. **Right-click `install.sh` → “Run In Konsole”.**  
   The installer will:
   - Request **sudo** and then:
     - Install `jq` if missing (needed to parse AnimationChanger’s JSON config).
     - Enable **linger** for your user so the watcher keeps running in Game Mode and after reboot.
   - Copy the sync script to `~/.local/bin/`.
   - Install the user `systemd` service and path units.
   - Enable the watcher.
   - Run a **one-time sync** of your current boot animations (if `jq` is present).

   If you decline sudo, **no changes are made** and the script prints exact manual commands you can run later.

---

## Uninstall

1. **Right-click `uninstall.sh` → “Run In Konsole”.**  
   The uninstaller will:
   - Stop and disable the watcher.
   - Remove only the symlinks it manages (those pointing into AnimationChanger’s downloads).
   - Delete the installed script and user units.
   - Ask for **sudo** to **disable linger** for your user (optional cleanup).
   - Leave `jq` installed (correct/safe behavior).

---

## Usage Notes
- This syncs **boot** animations only (not sleep/throbber).
- Keep AnimationChanger installed; this tool just bridges it to SteamOS’s default picker/shuffle.
- View logs any time:
  ~~~bash
  journalctl --user -u anim-boot-sync.service -f
  ~~~

## Troubleshooting (quick)
- Not seeing animations? Ensure AnimationChanger boot is set to **Default** and then:
  ~~~bash
  systemctl --user status anim-boot-sync.path
  systemctl --user start anim-boot-sync.service
  ~~~
- After a reboot, if it doesn’t run in Game Mode, make sure linger is enabled:
  ~~~bash
  sudo loginctl enable-linger "$USER"
  ~~~

---

## Disclaimer
This project’s documentation and setup scripts were created with assistance from **AI (OpenAI ChatGPT, model GPT-5)**.  
All code has been reviewed and tested manually, but please use at your own risk.
