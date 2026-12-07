# Fast 4K anime upscaler: Real-ESRGAN (realesr-animevideov3 x2) as an ONNX model, run on the GPU by VideoJaNai.
# Upscales anime videos to 4K and saves "<name> [4K Real-ESRGAN].mkv" next to each original. Originals are never touched.
#
# Use:  drop videos or folders onto "Upscale (drop videos or folders here).bat"
#   or: powershell -ExecutionPolicy Bypass -File Upscale-Anime-4K.ps1 "D:\Anime\Some Show" "D:\Anime\ep01.mkv"
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Paths)

# ---- settings -------------------------------------------------------------------------------------------------
# Where videojanai.exe is. Leave empty to look in a "videojanai" folder next to this script.
$VideoJaNai = ""
# Encoder. This is the NVIDIA setting it was tuned with (HEVC 10-bit, high quality).
# AMD or Intel graphics card? Set it to "" and VideoJaNai picks the right encoder for your card.
$Encoder = "hevc_nvenc -preset p7 -rc vbr -cq 18 -b:v 0 -profile:v main10"
# Final height. 1080p sources come out at exactly 2160 (4K); 720p ones are upscaled x2 and then resized to 2160.
$Height = 2160
# --------------------------------------------------------------------------------------------------------------

$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$model = Join-Path $here "2x_realesr-animevideov3_fp16.onnx"
$tag = " [4K Real-ESRGAN]"
$videoExt = ".mkv", ".mp4", ".avi", ".m4v", ".webm", ".ts", ".mov"

function Say($text, $color = "Gray") { Write-Host $text -ForegroundColor $color }

if (-not $VideoJaNai) {
    $found = Get-ChildItem -Path $here -Filter videojanai.exe -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $VideoJaNai = $found.FullName }
}
if (-not $VideoJaNai -or -not (Test-Path -LiteralPath $VideoJaNai)) {
    Say "videojanai.exe not found." Red
    Say "Unpack VideoJaNai (see README.txt) into a folder called 'videojanai' next to this script," Yellow
    Say "or put the full path to videojanai.exe in the settings at the top of Upscale-Anime-4K.ps1." Yellow
    exit 1
}
if (-not (Test-Path -LiteralPath $model)) { Say "The model file 2x_realesr-animevideov3_fp16.onnx is missing from $here" Red; exit 1 }
if (-not $Paths -or $Paths.Count -eq 0) { Say "Drop one or more videos or folders onto the .bat file (or pass them to this script)." Yellow; exit 1 }

# Collect videos: files as given, folders searched with all their subfolders. Skip results of earlier runs and 4K sources.
$videos = New-Object System.Collections.Generic.List[System.IO.FileInfo]
foreach ($p in $Paths) {
    if (Test-Path -LiteralPath $p -PathType Container) {
        Get-ChildItem -LiteralPath $p -Recurse -File | Where-Object { $videoExt -contains $_.Extension.ToLower() } | ForEach-Object { $videos.Add($_) }
    } elseif (Test-Path -LiteralPath $p -PathType Leaf) {
        $videos.Add((Get-Item -LiteralPath $p))
    } else { Say "Not found, skipped: $p" Yellow }
}
$todo = @()
foreach ($v in $videos) {
    if ($v.Name.Contains($tag) -or $v.Name -match '(?i)2160p|\[4K|\b4K\b|UHD' -or $v.Name.StartsWith(".")) { Say "Skip (already 4K): $($v.Name)" DarkGray; continue }
    $out = Join-Path $v.DirectoryName ($v.BaseName + $tag + ".mkv")
    if (Test-Path -LiteralPath $out) { Say "Skip (4K copy exists): $($v.Name)" DarkGray; continue }
    $todo += , @($v.FullName, $out)
}
if ($todo.Count -eq 0) { Say "Nothing to upscale." Yellow; exit 0 }
Say ("{0} video(s) to upscale. Roughly 15-30 minutes per 24-minute episode on a fast NVIDIA card." -f $todo.Count) Cyan

$ok = 0; $failed = @()
$i = 0
foreach ($job in $todo) {
    $i++
    $src, $out = $job
    $work = Join-Path (Split-Path $out) ("." + [IO.Path]::GetFileNameWithoutExtension($out) + ".working.mkv")
    Say ""
    Say ("[{0}/{1}] {2}" -f $i, $todo.Count, (Split-Path $src -Leaf)) White
    $vjArgs = @($src, "-o", $work, "--overwrite", "--model", $model, "--height", "$Height")
    if ($Encoder) { $vjArgs += @("--ffmpeg", $Encoder) }
    & $VideoJaNai @vjArgs
    if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $work) -and (Get-Item -LiteralPath $work).Length -gt 0) {
        Move-Item -LiteralPath $work -Destination $out
        Say "Done: $(Split-Path $out -Leaf)" Green
        $ok++
    } else {
        if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Force }
        Say "FAILED (exit code $LASTEXITCODE): $(Split-Path $src -Leaf). The original is untouched." Red
        $failed += (Split-Path $src -Leaf)
    }
}
Say ""
Say "Finished: $ok upscaled, $($failed.Count) failed." Cyan
foreach ($f in $failed) { Say "  failed: $f" Red }
