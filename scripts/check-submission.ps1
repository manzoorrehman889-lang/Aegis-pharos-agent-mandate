$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $Root

$Forbidden = @('^\.env$', '^cache/', '^out/', '^broadcast/')

$gitRoot = git rev-parse --show-toplevel 2>$null
if (-not $gitRoot) {
    Write-Host "WARN: not a git repository — skipping git ls-files check."
    Write-Host "Manually verify .env, cache/, out/, broadcast/ are not uploaded."
    exit 0
}

$Bad = git ls-files | Where-Object { $p = $_; $Forbidden | Where-Object { $p -match $_ } }
if ($Bad) {
    Write-Error "Forbidden paths tracked by git:`n$($Bad -join "`n")"
    exit 1
}

$Staged = git diff --cached --name-only 2>$null | Where-Object { $p = $_; $Forbidden | Where-Object { $p -match $_ } }
if ($Staged) {
    Write-Error "Forbidden paths staged:`n$($Staged -join "`n")"
    exit 1
}

Write-Host "OK: no .env, cache/, out/, or broadcast/ in git index."
Write-Host "Run: forge test && npm run demo"
