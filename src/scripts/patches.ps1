# The port's changes to ps2-web-recomp, as patch files in src\patches (one per part, domains.txt says
# which file goes where). Dot-sourced by fetch-tools.ps1 and update-patch.ps1.

# The patch files of a folder, in the order they are applied (by name; they touch different files,
# so the order doesn't change the result).
function Get-PatchFiles([string]$Dir) {
    @(Get-ChildItem -Path $Dir -Filter *.patch -File | Sort-Object Name)
}

# One hash for the whole set (each file's name and SHA-256): what a checkout of tools\ps2-web-recomp
# was made with.
function Get-PatchSetHash([string]$Dir) {
    $lines = Get-PatchFiles $Dir | ForEach-Object { "$($_.Name) $((Get-FileHash $_.FullName -Algorithm SHA256).Hash)" }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $bytes = [System.Text.Encoding]::UTF8.GetBytes(($lines -join "`n"))
    ($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString("X2") }) -join ''
}

# domains.txt: a patch name, then the file patterns it holds.
function Read-PatchDomains([string]$File) {
    $domains = @()
    foreach ($line in Get-Content $File) {
        $line = $line.Trim()
        if ($line -eq '' -or $line.StartsWith('#')) { continue }
        $words = @($line -split '\s+')
        $domains += , [pscustomobject]@{ Name = $words[0]; Patterns = @($words | Select-Object -Skip 1) }
    }
    $domains
}

# The patch a changed file goes to: the first domain with a pattern it matches, else "other".
function Get-PatchDomain($Domains, [string]$Path) {
    foreach ($d in $Domains) {
        foreach ($p in $d.Patterns) { if ($Path -like $p) { return $d.Name } }
    }
    "other"
}
