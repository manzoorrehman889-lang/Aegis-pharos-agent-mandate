$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$Out = Join-Path $Root "docs\slither-report.txt"
if (-not (Get-Command slither -ErrorAction SilentlyContinue)) {
    Write-Error "slither not found. Install: pip install slither-analyzer. See docs/slither-report.txt for baseline."
    exit 1
}
slither "$Root\src\" --config-file "$Root\slither.config.json" | Tee-Object -FilePath $Out
