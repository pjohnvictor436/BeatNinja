# BeatNinja

Automatic music-video editing for DaVinci Resolve on Apple Silicon Macs.

## Install or update

Open Terminal, paste this line, and press Return:

```bash
curl -fsSL https://raw.githubusercontent.com/pjohnvictor436/BeatNinja/main/install.sh | bash
```

It never asks for your password, and it installs nothing outside your own user folder. Run the same line again to update: it removes every old version first, and keeps your licence.

## Activate

1. Open DaVinci Resolve, then go to **Workspace > Scripts > BeatNinja > BeatNinja**.
2. In the **Licence** tab, paste your key (it looks like `BN-XXXX-XXXX-XXXX-XXXX`) and press **Activate**.

Activating needs the internet. After that, BeatNinja checks your licence each time it starts, and it keeps working offline for up to 14 days at a time.

Your key works on 1 Mac. **New Mac?** Type your key in the Licence tab there and press **Move here**: BeatNinja moves to the new Mac and stops on the old one, even if the old Mac is lost or broken. A key can move 6 times in any 12 months.

Need help? DM [@victr.john](https://instagram.com/victr.john) on Instagram.

## Needs

- An Apple Silicon Mac with macOS 14 Sonoma or newer
- DaVinci Resolve Studio 21.0.4 or newer (21.1 or newer is best; older versions can't run BeatNinja)
- Python 3.11 to 3.15 for Resolve's scripts. DaVinci Resolve 21.1 and newer include their own Python. For 21.0.4 to 21.0.x, the installer tells you what to download from python.org.

## Files it installs

- `~/Library/Application Support/BeatNinja/`: the program and its AI models (about 220 MB)
- `~/Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts/Utility/BeatNinja`: the menu entry (a folder)

## Uninstall

Open Terminal, paste this line, and press Return:

```bash
curl -fsSL https://raw.githubusercontent.com/pjohnvictor436/BeatNinja/main/uninstall.sh | bash
```

It removes BeatNinja and everything it made: the program, the menu entry, song analyses, problem reports and logs. It works without internet. Your key stays yours: install again on the same Mac and BeatNinja is licensed again by itself. Your songs, footage and Resolve projects are never touched.
