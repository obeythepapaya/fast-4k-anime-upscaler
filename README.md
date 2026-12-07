# Fast 4K Anime Upscaler

Turns 1080p (or 720p) anime episodes into 4K with **Real-ESRGAN**, the anime video model
(`realesr-animevideov3`, x2), rebuilt as an ONNX model so [VideoJaNai](https://github.com/the-database/VideoJaNai)
can run it on your graphics card. Same picture as regular Real-ESRGAN, about 4x faster: roughly
**15–30 minutes per 24-minute episode** on a fast NVIDIA card.

Each video gets a new file next to it: `<name> [4K Real-ESRGAN].mkv`.
All audio tracks, subtitles and fonts are kept. **Your original files are never changed or deleted.**

## Download

**[Download the ZIP](https://github.com/obeythepapaya/fast-4k-anime-upscaler/archive/refs/heads/main.zip)** and unpack it anywhere.

## What you need

- Windows 10 or 11
- An NVIDIA GeForce RTX card works best (RTX 20 series or newer). AMD, Intel and older NVIDIA
  cards also work, more slowly (see [AMD / Intel cards](#amd--intel-cards)).
- An up-to-date graphics driver
- VideoJaNai (free), see setup step 1

## Setup (once)

1. Download **`videojanai-windows-x64.zip`** from
   [VideoJaNai's releases](https://github.com/the-database/VideoJaNai/releases).
   Unpack it into a folder called **`videojanai`** inside the upscaler folder, so you end up with:
   ```
   fast-4k-anime-upscaler-main\videojanai\videojanai.exe
   ```
2. Open a command prompt in that `videojanai` folder (click File Explorer's address bar, type
   `cmd`, press Enter) and run:
   ```
   videojanai setup --no-rife
   ```
   It detects your graphics card and downloads what it needs (a few hundred MB). Wait until it
   says it's done.

## Use

Drag anime videos, or whole folders, onto **`Upscale (drop videos or folders here).bat`**.

A window opens and works through them one at a time. Folders are searched with all their
subfolders. Videos that are already 4K, or that already have a 4K copy, are skipped, so you can
drop the same folder again later to do only the new episodes.

Keep the window open until it says **Finished**. If a video fails, its original is untouched and
the window lists it at the end. The PC is fully busy while it runs, so don't game at the same time.

## AMD / Intel cards

Open `Upscale-Anime-4K.ps1` in Notepad and change

```powershell
$Encoder = "hevc_nvenc -preset p7 -rc vbr -cq 18 -b:v 0 -profile:v main10"
```

to

```powershell
$Encoder = ""
```

so VideoJaNai picks the right video encoder for your card.

## Settings

At the top of `Upscale-Anime-4K.ps1`:

| Setting | What it does |
|---|---|
| `$VideoJaNai` | Full path to `videojanai.exe`, if you keep VideoJaNai somewhere else |
| `$Encoder` | Video encoder settings. `-cq 18` = high quality; a higher number gives smaller files with a little less detail |
| `$Height` | Final height; `2160` = 4K |

## What's in here

| File | |
|---|---|
| `2x_realesr-animevideov3_fp16.onnx` | The model |
| `Upscale-Anime-4K.ps1` | The script |
| `Upscale (drop videos or folders here).bat` | Drag-and-drop starter for the script |
| `LICENSE-Real-ESRGAN.txt` | The model's license (BSD 3-Clause) |
| `how the model was made/` | The converter that rebuilt the official Real-ESRGAN ncnn model (`realesr-animevideov3-x2`) as ONNX. It checks that every byte of the original weights is used, and a test frame came out identical to the ncnn version. Not needed to upscale. |

## Credits

- [Real-ESRGAN](https://github.com/xinntao/Real-ESRGAN) by Xintao Wang et al. (BSD 3-Clause)
- [VideoJaNai](https://github.com/the-database/VideoJaNai) by the-database
