<#
.SYNOPSIS
  Mem-parse dan mengompilasi semua skrip Luau memakai Luau CLI resmi (tools/bin/luau-compile.exe).
  Default memeriksa seluruh src/**/*.luau; keluar dengan kode 1 bila ada satu pun error parse/kompilasi.
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\cek_luau.ps1
  powershell -ExecutionPolicy Bypass -File tools\cek_luau.ps1 -Paths src, tools\beban
#>
param(
	[string[]]$Paths = @("src")
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$compiler = Join-Path $PSScriptRoot "bin\luau-compile.exe"

if (-not (Test-Path $compiler)) {
	Write-Error "Luau CLI tidak ditemukan di $compiler"
	exit 2
}

$files = @()
foreach ($p in $Paths) {
	$resolved = if ([System.IO.Path]::IsPathRooted($p)) { $p } else { Join-Path $repoRoot $p }
	if (Test-Path $resolved -PathType Leaf) {
		$files += Get-Item $resolved
	} elseif (Test-Path $resolved -PathType Container) {
		$files += Get-ChildItem -Path $resolved -Recurse -File -Filter "*.luau" | Sort-Object FullName
	} else {
		Write-Error "Path tidak ditemukan: $resolved"
		exit 2
	}
}

if ($files.Count -eq 0) {
	Write-Error "Tidak ada file .luau yang diperiksa."
	exit 2
}

$failed = New-Object System.Collections.Generic.List[string]
$checked = 0

foreach ($f in $files) {
	$checked += 1
	$rel = $f.FullName
	if ($rel.StartsWith($repoRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
		$rel = $rel.Substring($repoRoot.Length).TrimStart('\', '/')
	}

	$prevEap = $ErrorActionPreference
	$ErrorActionPreference = "Continue"
	$out = & $compiler --null $f.FullName 2>&1
	$code = $LASTEXITCODE
	$ErrorActionPreference = $prevEap

	if ($code -ne 0) {
		$msg = ($out | ForEach-Object { $_.ToString() }) -join "`n  "
		$failed.Add("PARSE/COMPILE FAIL [$rel]:`n  $msg")
	}

	$semiHits = Select-String -Path $f.FullName -Pattern '^\s*;\s*\('
	foreach ($h in $semiHits) {
		$failed.Add("HAZARD ';(' [$rel`:$($h.LineNumber)]: $($h.Line.Trim())")
	}
}

if ($failed.Count -gt 0) {
	Write-Output "CEK_LUAU_FAIL: $($failed.Count) masalah pada $checked file:"
	foreach ($item in $failed) {
		Write-Output $item
	}
	exit 1
}

Write-Output "CEK_LUAU_PASS: $checked/$checked file Luau valid (0 error parse/kompilasi, 0 hazard ';(')."
exit 0
