# Writes the changes in tools\ps2-web-recomp (everything that differs from the pinned upstream
# commit, new files included) into src\patches, one patch per part of the port (src\patches\domains.txt
# says which file goes where), so they are kept in git. Run it after changing the recompiler or the
# runtime. A patch file no change goes to any more is deleted.
#   -Check  writes nothing: exits with 1 when tools\ps2-web-recomp has changes the patches do not
#           hold (clean-build.bat uses it before it deletes the folder)
param([switch]$Check)
$ErrorActionPreference = "Stop"
$root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$recomp = Join-Path $root "tools\ps2-web-recomp"
$patches = Join-Path $root "src\patches"
. (Join-Path $PSScriptRoot "patches.ps1")
if (-not (Test-Path (Join-Path $recomp ".git"))) {
    if ($Check) { exit 0 }
    throw "tools\ps2-web-recomp is not there: build once to fetch it"
}

$out = $patches
if ($Check) {
    $out = Join-Path $recomp ".git\castlevania-check"
    if (Test-Path $out) { Remove-Item $out -Recurse -Force }
    New-Item -ItemType Directory $out | Out-Null
}
$domains = Read-PatchDomains (Join-Path $patches "domains.txt")
git -C $recomp add -A
if ($LASTEXITCODE -ne 0) { throw "git add failed" }
$written = @()
$unmapped = @()
try {
    $changed = @(git -C $recomp diff --cached --no-renames --name-only HEAD)
    if ($LASTEXITCODE -ne 0) { throw "git diff failed" }
    $groups = [ordered]@{}
    foreach ($d in $domains) { $groups[$d.Name] = @() }
    $groups["other"] = @()
    foreach ($f in $changed) {
        $name = Get-PatchDomain $domains $f
        if ($name -eq "other") { $unmapped += $f }
        $groups[$name] += $f
    }
    foreach ($name in $groups.Keys) {
        if ($groups[$name].Count -eq 0) { continue }
        # --output writes the bytes as they are (a PowerShell redirect would re-encode them).
        git -C $recomp diff --cached --binary --no-renames HEAD "--output=$(Join-Path $out "$name.patch")" -- @($groups[$name])
        if ($LASTEXITCODE -ne 0) { throw "git diff failed" }
        $written += "$name.patch"
    }
} finally {
    git -C $recomp reset -q
}
Get-PatchFiles $out | Where-Object { $written -notcontains $_.Name } | Remove-Item

if ($Check) {
    $same = (Get-PatchSetHash $out) -eq (Get-PatchSetHash $patches)
    Remove-Item $out -Recurse -Force
    if ($same) { exit 0 }
    "tools\ps2-web-recomp has changes that the patches in src\patches do not hold."
    exit 1
}
Set-Content -Encoding ascii (Join-Path $recomp ".git\castlevania-patch.sha256") (Get-PatchSetHash $patches)
foreach ($p in Get-PatchFiles $patches) {
    $files = (Select-String -Path $p.FullName -Pattern '^diff --git').Count
    $lines = (Get-Content $p.FullName | Measure-Object -Line).Lines
    "  {0,-24} {1,3} files {2,6} lines" -f $p.Name, $files, $lines
}
"Saved src\patches ($($changed.Count) files changed from upstream)"
if ($unmapped.Count) { "Not in src\patches\domains.txt, so in other.patch: $($unmapped -join ', ')" }
