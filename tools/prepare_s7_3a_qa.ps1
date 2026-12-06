param(
    [string]$Candidate = 'design/garden-guard/s7-3a-campaign/review-catalog'
)

$ErrorActionPreference = 'Stop'
$workspace = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$game = Join-Path $workspace 'game'
$review = (Resolve-Path (Join-Path $workspace "$Candidate/data/campaign_s7")).Path
$project = Join-Path $workspace ('tmp/s7-3a-formal-qa-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Force -Path $project, "$project/data", "$project/data/campaign_s7", "$project/.godot"

Copy-Item -LiteralPath "$game/project.godot" -Destination $project
foreach ($folder in @('assets', 'scripts', 'native', 'scenes', 'tests')) {
    New-Item -ItemType Junction -Path "$project/$folder" -Target "$game/$folder" | Out-Null
}
Get-ChildItem -File -LiteralPath "$game/data" | Copy-Item -Destination "$project/data"
Get-ChildItem -Directory -LiteralPath "$game/data" | Where-Object Name -ne 'campaign_s7' | ForEach-Object {
    New-Item -ItemType Junction -Path "$project/data/$($_.Name)" -Target $_.FullName | Out-Null
}
Get-ChildItem -LiteralPath "$game/data/campaign_s7" | Where-Object Name -NotIn @('world.json', 's7_3', 's7_3_history') | ForEach-Object {
    if ($_.PSIsContainer) {
        New-Item -ItemType Junction -Path "$project/data/campaign_s7/$($_.Name)" -Target $_.FullName | Out-Null
    } else {
        Copy-Item -LiteralPath $_.FullName -Destination "$project/data/campaign_s7"
    }
}
Copy-Item -LiteralPath "$review/world.json" -Destination "$project/data/campaign_s7"
Copy-Item -LiteralPath "$review/s7_3" -Destination "$project/data/campaign_s7" -Recurse
if (Test-Path -LiteralPath "$review/s7_3_history") {
    Copy-Item -LiteralPath "$review/s7_3_history" -Destination "$project/data/campaign_s7" -Recurse
}
foreach ($name in @('global_script_class_cache.cfg', 'uid_cache.bin', 'extension_list.cfg')) {
    Copy-Item -LiteralPath "$game/.godot/$name" -Destination "$project/.godot"
}
New-Item -ItemType Junction -Path "$project/.godot/imported" -Target "$game/.godot/imported" | Out-Null

[PSCustomObject]@{
    project = [IO.Path]::GetRelativePath($workspace, $project)
    world_sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath "$project/data/campaign_s7/world.json").Hash
    evidence = [IO.Path]::GetRelativePath($workspace, ($project + '-evidence'))
}
