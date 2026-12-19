param(
	[switch]$RequireLiveIds
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$luauExe = Join-Path $PSScriptRoot "bin\luau.exe"
$cfgPath = Join-Path $repoRoot "src\shared\Config\MonetizationConfig.luau"
$testPath = Join-Path $PSScriptRoot "cek_monetisasi_headless.luau"

if (-not (Test-Path $luauExe)) {
	Write-Error "luau.exe tidak ditemukan di $luauExe"
	exit 2
}

$shim = @'
local Color3 = {
	fromRGB = function(r, g, b)
		return { R = r / 255, G = g / 255, B = b / 255 }
	end,
}
'@

$cfgSrc = Get-Content -Path $cfgPath -Raw -Encoding UTF8
$testSrc = Get-Content -Path $testPath -Raw -Encoding UTF8
$reqFlag = if ($RequireLiveIds) { "true" } else { "false" }

$combined = @"
$shim
local _cfg = (function()
$cfgSrc
end)()
local _runner = (function()
$testSrc
end)()
_runner(_cfg, $reqFlag)
"@

$tmp = Join-Path $env:TEMP ("cek_monetisasi_" + [guid]::NewGuid().ToString("N") + ".luau")
try {
	[System.IO.File]::WriteAllText($tmp, $combined, (New-Object System.Text.UTF8Encoding($false)))
	& $luauExe $tmp
	$code = $LASTEXITCODE
} finally {
	if (Test-Path $tmp) {
		Remove-Item $tmp -Force -ErrorAction SilentlyContinue
	}
}

if ($code -ne 0) {
	exit $code
}

# Cek statis lintas src/ untuk sisa istilah lama & bahasa developer pada UI pemain
$badHits = Get-ChildItem -Path (Join-Path $repoRoot "src") -Recurse -Filter "*.luau" |
	Select-String -Pattern '"x2_komisi"|cash_pack_small|cash_pack_med|cash_pack_large|Toko VIP \[Draft\]|UJI COBA GRATIS|COBA PAKET|BUY NOW!!!|PENDING_ARYA'
if ($badHits) {
	Write-Output "STATIC_MONETISASI_FAIL: ditemukan referensi lama/terlarang:"
	foreach ($h in $badHits) {
		Write-Output ("  " + $h.Path + ":" + $h.LineNumber + ": " + $h.Line.Trim())
	}
	exit 1
}

Write-Output "STATIC_MONETISASI_PASS: 0 sisa referensi terlarang di src/."
exit 0
