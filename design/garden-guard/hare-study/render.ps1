# From project root. Requires Node with @napi-rs/canvas, FFmpeg and Microsoft YaHei.
$ErrorActionPreference = 'Stop'
$base = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
$original = @{}
try {
    foreach ($name in 'APPDATA','LOCALAPPDATA','TEMP') {
        $original[$name] = (Get-Item "env:$name").Value
        $p = New-Item -Type Directory -Path (Join-Path $base $name)
        Set-Item "env:$name" $p.FullName
    }
    node design/garden-guard/hare-study/study.cjs --test-user
    if ($LASTEXITCODE) { throw 'Render failed' }
    $d = $PSScriptRoot
    ffmpeg -loglevel error -y -framerate 60 -i "$env:TEMP/hop%d.png" -vf "fps=25,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=3" -loop 0 "$d/compare.gif"
    if ($LASTEXITCODE) { throw 'GIF encode failed' }
    ffmpeg -loglevel error -y -framerate 60 -i "$env:TEMP/hop%d.png" -filter_complex "[0:v]split[a][b];[a]loop=loop=9:size=36:start=0,setpts=N/(60*TB)[fast];[b]loop=loop=2:size=36:start=0,setpts=N/(20*TB)[slow];[fast][slow]concat=n=2:v=1:a=0,fps=60[out]" -map "[out]" -c:v libx264 -threads 3 -crf 15 -pix_fmt yuv420p -movflags +faststart "$d/compare.mp4"
    if ($LASTEXITCODE) { throw 'MP4 encode failed' }
    ffprobe -v error -show_entries format=duration "$d/compare.mp4"
} finally {
    foreach ($name in $original.Keys) { Set-Item "env:$name" $original[$name] }
}
