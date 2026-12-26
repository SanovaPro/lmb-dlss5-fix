# DLSS 5 fix for LarpMoreBetter 0.9.0

Unofficial fix for DLSS 5 (neural rendering) in [LarpMoreBetter](https://github.com/larp-more-better/larp-more-better) 0.9.0. NVIDIA RTX only.

## What it fixes

- **No more almost black picture.** LMB ran DLSS 5 before the game applied exposure and tone mapping. Now it runs on the finished frame, right before frame generation.
- **DLSS 5 actually turns on.** LMB 0.9.0 looked for `nvngx_dlssnr.dll` in a different folder than the one it tells you to use.
- **You can see it's on.** The detailed counter says `DLSS 5` while the picture really goes through it.

No shader recompile, and LMB's own files stay untouched.

## What I did

- Got DLSS 5 running on the finished frame in the new native engine of 0.9.0. That part is based on [PR #863](https://github.com/larp-more-better/larp-more-better/pull/863) by dcastell1, which was made for an older version.
- Found out why DLSS 5 doesn't turn on in 0.9.0, and fixed it.
- Added DLSS 5 to the detailed counter, and frame counts to the log.
- Fixed a low-level crash bug (`cmpxchg16b` in the async order ring) that I ran into on the way.
- Made the installer and uninstaller, so nobody has to edit the config by hand.

## Install

1. Close the game and the launcher.
2. Download `LMB-0.9.0-DLSS5-fix.zip` from [Releases](../../releases) and unzip it anywhere. The green **Code** button only gives you the source.
3. Double-click `Install.bat`. It finds your LMB folder and does the rest.
4. Start `larp-launcher.exe` and press Play. Don't start `larp.exe` directly, that loads the normal version.

You need your own `nvngx_dlssnr.dll`. It's NVIDIA's file and isn't included. Put it in your LMB folder:

| Card | Folder |
| --- | --- |
| RTX 50 | `bin\dlssnr\fp8` |
| RTX 20, 30, 40 | `bin\dlssnr\fp16` |

### Check that it works

`F10` > **Overlay & HUD** > **Performance Overlay** > **Detailed**. The counter should say `DLSS RR + DLSS 5` or `DLSS + DLSS 5`.

To compare, go to `F10` > **Experimental** > **Advanced** > **DLSS 5 Intensity** and switch between 0% and 100%.

## Remove

Double-click `Uninstall.bat`. **Do this before you update LMB too**, the fix only works with 0.9.0.

## What the installer does

- Copies `larp_runtime.dll` to `dlss5-fix` in your LMB folder.
- Saves your current `lmb.toml` as `lmb.toml.before-dlss5-fix`.
- Changes three lines in `lmb.toml`:

```toml
[graphics]
dlss_nr = true

[overrides]
LARP_RUNTIME_DLL = "C:\\your\\LMB\\folder\\dlss5-fix\\larp_runtime.dll"
LARP_DLSS_NR_MODEL = "1"
```

It doesn't need admin rights and doesn't download anything. If you'd rather do it by hand, those are all the steps. The script is [`setup.ps1`](setup.ps1).

## Known limits

- Tested on one RTX 50 card in SDR. HDR and RTX 20, 30 and 40 cards are untested.
- LMB 0.9.0 only. The installer stops if it finds another version.

## Build it yourself

You need the same tools as for LMB itself: Visual Studio 2022 Build Tools with C++, the Windows SDK and Rust 1.98.1.

```powershell
git clone -c core.autocrlf=false --branch v0.9.0 --depth 1 https://github.com/larp-more-better/larp-more-better
cd larp-more-better
git apply path\to\lmb-0.9.0-dlss5-fix.patch
$env:RUSTFLAGS = "-C target-cpu=x86-64-v3"
cargo build --profile dist --locked --target x86_64-pc-windows-msvc -p larp --lib
```

The result is `target\x86_64-pc-windows-msvc\dist\larp_runtime.dll`. The complete patched source is also attached to the release.

The installer only accepts the `larp_runtime.dll` from the release. For your own build, put its SHA-256 in `$DllHash` at the top of `setup.ps1`.

## Credits

- **dcastell1**: [PR #863](https://github.com/larp-more-better/larp-more-better/pull/863), the code that runs DLSS 5 on the finished frame.
- The LarpMoreBetter team, and CuddlyBlanket for larp-frontier.

## License

[GPL-3.0-or-later](LICENSE), same as LMB. Libraries linked into the engine are listed in [THIRD-PARTY.txt](THIRD-PARTY.txt).

Not affiliated with NVIDIA, Rockstar Games or Take-Two. No game files or NVIDIA files are included.
