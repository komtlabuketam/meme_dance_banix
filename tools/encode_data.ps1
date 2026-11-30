# Encrypts the plain data index into the files the app downloads.
#   src\meme_dance_banix-get-data.json       -> Json\meme_dance_banix-get-data.txt       (release builds)
#   src\meme_dance_banix-get-data-test.json  -> Json\meme_dance_banix-get-data-test.txt  (debug builds)
# src\ is gitignored: never push the plain JSON. Same cipher as bzlibs.util.JsonCipher.
# The key is NOT stored here: it is read from ENCRYPT_KEY in the app's build.gradle (or pass -Gradle <path>).
# Usage (from the repo root):  powershell -ExecutionPolicy Bypass -File tools\encode_data.ps1
param([string]$Gradle = 'D:\BAZOOKA\2026\android_meme_dance_banix\app\build.gradle')

$ErrorActionPreference = 'Stop'
$m = [regex]::Match([System.IO.File]::ReadAllText($Gradle), 'def ENCRYPT_KEY = "\\"([0-9a-fA-F]+)\\""')
if (-not $m.Success) { throw "ENCRYPT_KEY not found in $Gradle" }
$root = Split-Path -Parent $PSScriptRoot
$shift = [int][System.Numerics.BigInteger]::Remainder(
    [System.Numerics.BigInteger]::Parse('0' + $m.Groups[1].Value, [System.Globalization.NumberStyles]::HexNumber), 96)

function Encode([string]$text) {
    $parts = New-Object System.Collections.Generic.List[string]
    foreach ($ch in $text.ToCharArray()) {
        $c = [int]$ch
        if ($c -gt 127) { $parts.Add([string]$c) }
        else { $parts.Add([string]((((($c - 32 + $shift) % 96) + 96) % 96) + 32)) }
    }
    return [string]::Join('-', $parts)
}

function Decode([string]$enc) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($p in $enc.Split('-')) {
        $c = [int]$p
        if ($c -gt 127) { [void]$sb.Append([char]$c) }
        else { [void]$sb.Append([char]((((($c - 32 - $shift) % 96) + 96) % 96) + 32)) }
    }
    return $sb.ToString()
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
foreach ($name in 'meme_dance_banix-get-data', 'meme_dance_banix-get-data-test') {
    $src = Join-Path $root "src\$name.json"
    if (-not (Test-Path $src)) { Write-Host "skip $name (no src file)"; continue }
    $text = [System.IO.File]::ReadAllText($src, $utf8)
    $null = $text | ConvertFrom-Json   # stop on invalid JSON
    # the cipher only round-trips printable ASCII, so drop line breaks/tabs (never legal inside JSON strings)
    $text = $text -replace "[`r`n`t]", ''
    $enc = Encode $text
    if ((Decode $enc) -ne $text) { throw "round-trip failed for $name" }
    $out = Join-Path $root "Json\$name.txt"
    [System.IO.File]::WriteAllText($out, $enc, $utf8)
    Write-Host "ok $name -> Json\$name.txt ($($text.Length) chars)"
}
