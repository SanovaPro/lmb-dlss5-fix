# DLSS 5 fix for LarpMoreBetter 0.9.1

Unofficial fix for [LarpMoreBetter](https://github.com/larp-more-better/larp-more-better) 0.9.1. It makes DLSS 5 (neural rendering) work on NVIDIA RTX 20, 30, 40 and 50, and it can start TrueKeys, which LMB 0.9 doesn't do by itself.

## What it does

**DLSS 5**

- **No more almost black picture.** LMB runs DLSS 5 before the game applies exposure and tone mapping. Here it runs on the finished frame, right before frame generation.
- **It actually turns on.** LMB looks for `nvngx_dlssnr.dll` in a different folder than the one it tells you to use.
- **RTX 20, 30 and 40 can use it too.** NVIDIA's own file only runs on RTX 50. These cards need the openNR one, and LMB can't load it because it isn't signed. See [The DLSS 5 file](#the-dlss-5-file).
- **You can trade detail for FPS.** `F10` > **Labs** > **DLSS 5 Resolution** goes from 100% down to 25%. DLSS 5 works on a smaller picture and only its changes go back onto your full-size one, so the game itself stays sharp.
- **You can pick the look in the game.** **DLSS 5 Style**: Standard, Natural or Cinematic. It changes right away and stays after a restart.
- **You can see what it does.** The detailed counter says `DLSS 5` while the picture really goes through it, and how many ms it takes. If it's off, the text under the DLSS 5 rows in F10 tells you why.
- **It works with every frame generator**, and with Frame Warp.

**Keyboard, mouse and mods**

- **TrueKeys works in LMB 0.9.** Without this, LMB sees TrueKeys, turns its own keyboard and mouse off, and then never starts TrueKeys, so no key does anything. The installer asks if you want it. You need [TrueKeys](https://github.com/FiveNine/truekeys) in your game folder, it isn't included.
- **Mods load.** VISE loads from `bin`, where the launcher puts it, mods in `bin\mods` are found, and mods that need `ViceHook.dll` load after it.
- **Real Car Logos works.** LMB 0.9 reads most of the game in a new, faster way that [this mod](https://github.com/robin00795/gta6-real-car-logos) can't follow. Its badges don't show up, and its car names crash the game while it loads. The fix reads the parts the mod replaces the old way and everything else the fast way. It also corrects 18 car files that the mod (version 2.0) mixes up. The mod isn't included.

Everything from the LMB 0.9.1 hotfix is in too. No shader recompile, and LMB's own files stay untouched.

## Install

1. Update LMB to 0.9.1 and let Native Setup finish.
2. Close the game and the launcher.
3. Put the right DLSS 5 file in LMB, see below.
4. Download `LMB-0.9.1-DLSS5-fix-v1.3.zip` from [Releases](../../releases) and unzip it anywhere. The green **Code** button only gives you the source.
5. Double-click `Install.bat`. It finds your LMB folder, checks your card and your file, and does the rest.
6. Start `larp-launcher.exe` and press Play. Don't start `larp.exe` directly, that loads the normal version.

Already using an older version of this fix? Just run the new `Install.bat`. You keep the style you had.

### The DLSS 5 file

You need your own `nvngx_dlssnr.dll`. It isn't included.

| Card | File | Folder in LMB |
| --- | --- | --- |
| RTX 50 | NVIDIA's own | `bin\dlssnr\fp8` |
| RTX 20, 30, 40 | the openNR FP16 build of 310.9.16 | `bin\dlssnr\fp16` |

[openNR](https://github.com/clshortfuse/openNR) is a tool that rebuilds NVIDIA's file so it also runs on RTX 20, 30 and 40. If you have VODKA, it's the file that **Get Runtimes** puts in `dlss-nr-compat`. The right one has 276,162,560 bytes and this SHA-256:

```
CDFA6C1EC784867182164C7836F324F087B5C9F374D0C9FE46F54999FEABF3ED
```

The fix loads this exact file or one signed by NVIDIA, nothing else. With the openNR file you also need:

- NVIDIA driver 610.88 or newer, on Windows. It doesn't run on Linux.
- DLSS frame generation at 2x or off. Above 2x, or with an MFG unlocker, DLSS 5 pauses, because the two together can hang the graphics driver. It comes back when you go to 2x.

DLSS 5 is heavy on these cards, so the installer starts them at 50% **DLSS 5 Resolution**. You can change it in F10 at any time.

### Check that it works

`F10` > **Overlay** > **Performance Overlay** > **Detailed**. The counter should say `DLSS RR + DLSS 5` or `DLSS + DLSS 5`.

To compare, go to `F10` > **Labs** > **Advanced** > **DLSS 5 Intensity** and switch between 0% and 100%.

If a DLSS 5 row says "Overridden by [overrides]", there's a `LARP_DLSS_NR_...` line for it in your `lmb.toml`. Delete that line and F10 can change it again.

### TrueKeys on or off

The installer only asks if TrueKeys is in your game folder. Run `Install.bat` again to change your answer. If TrueKeys can't start, LMB's own keyboard and mouse stay on, and `logs\play.log` says why.

If your `truekeys.ini` says `vodka = on`, change it to `off`.

## Remove

Double-click `Uninstall.bat`. **Do this before you update LMB too**, the fix only works with 0.9.1.

## What the installer does

- Copies `larp_runtime.dll` to `dlss5-fix` in your LMB folder.
- Saves your current `lmb.toml` as `lmb.toml.before-dlss5-fix`.
- Changes these lines in `lmb.toml`:

```toml
[graphics]
dlss_nr = true
dlss_nr_model = "natural"   # only if you haven't picked a style yet
dlss_nr_scale = 50          # only on RTX 20, 30 and 40, and only if it isn't set yet

[overrides]
LARP_RUNTIME_DLL = "C:\\your\\LMB\\folder\\dlss5-fix\\larp_runtime.dll"
LARP_DLSS_NR_VERIFY = "0"   # only for the openNR file
LARP_TRUEKEYS = "1"         # only if you have TrueKeys, "0" if you said no
```

`LARP_DLSS_NR_VERIFY` is there because the launcher turns DLSS 5 off when its file has no signature, and the openNR one has none. The fix checks the file itself. If there's a `LARP_NATIVE_KBM_PASSTHROUGH` line, your TrueKeys answer replaces it. `Uninstall.bat` puts all of this back.

It doesn't need admin rights and doesn't download anything. If you'd rather do it by hand, those are all the steps. The script is [`setup.ps1`](setup.ps1).

## Known limits

- **I only have an RTX 50.** RTX 20, 30 and 40 are untested so far, so please tell me how it runs on yours.
- Tested in SDR. HDR is untested.
- LMB 0.9.1 only. The installer stops if it finds another version.
- LMB's own engine is built with profile-guided optimization and this one isn't, so it may be a bit slower in CPU-heavy places.

If something doesn't work, send me the lines with `DLSS 5`, `TrueKeys` or `dstorage` from `logs\play.log.err` in your LMB folder. Check them for your user name first.

## Build it yourself

You need the same tools as for LMB itself: Visual Studio 2022 Build Tools with C++, the Windows SDK and Rust 1.98.1.

```powershell
git clone -c core.autocrlf=false --branch v0.9.1 --depth 1 https://github.com/larp-more-better/larp-more-better
cd larp-more-better
git apply path\to\lmb-0.9.1-dlss5-fix.patch
$env:RUSTFLAGS = "-C target-cpu=x86-64-v3"
cargo build --profile dist --locked --target x86_64-pc-windows-msvc -p larp --lib
```

The result is `target\x86_64-pc-windows-msvc\dist\larp_runtime.dll`. The complete patched source is also attached to the release.

The installer only accepts the `larp_runtime.dll` from the release. For your own build, put its SHA-256 in `$DllHash` at the top of `setup.ps1`.

## Credits

- **dcastell1**: [PR #863](https://github.com/larp-more-better/larp-more-better/pull/863), the code that runs DLSS 5 on the finished frame, and [PR #861](https://github.com/larp-more-better/larp-more-better/pull/861), the style setting.
- **Steven Jarboe**: [PR #642](https://github.com/larp-more-better/larp-more-better/pull/642), loading the openNR file on RTX 40. It goes back to work by **Git-Uzair** and **morphberry** in LarpCity.
- **clshortfuse**: [openNR](https://github.com/clshortfuse/openNR).
- **typewordgorkem**: [PR #704](https://github.com/larp-more-better/larp-more-better/pull/704), DLSS 5 with Frame Warp and native frame generation.
- **Zaxoosh**: [PR #1051](https://github.com/larp-more-better/larp-more-better/pull/1051), finding VISE and mods in the native version.
- **FiveNine** and contributors: [TrueKeys](https://github.com/FiveNine/truekeys).
- **robin00795**: [Real Car Logos](https://github.com/robin00795/gta6-real-car-logos).

## License

[GPL-3.0-or-later](LICENSE), same as LMB. Libraries linked into the engine are listed in [THIRD-PARTY.txt](THIRD-PARTY.txt).
