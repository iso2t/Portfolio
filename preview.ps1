param(
    [ValidateRange(1, 65535)]
    [int]$Port = 8000
)

$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath $PSScriptRoot
try {
    opam exec --switch=. -- py -3 scripts/preview.py $Port
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
