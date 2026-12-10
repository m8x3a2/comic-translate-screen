[CmdletBinding()]
param(
    [ValidateSet('android-arm64', 'android-x64')]
    [string[]] $TargetPlatform = @('android-arm64')
)

$ErrorActionPreference = 'Stop'
$repository = Split-Path -Parent $PSScriptRoot
$revision = git -C $repository rev-parse HEAD
if ($LASTEXITCODE -ne 0) { throw 'Could not read the Git revision.' }
$changes = git -C $repository status --porcelain
if ($LASTEXITCODE -ne 0) { throw 'Could not check the Git working tree.' }
if ($changes) { $revision += '-dirty' }

Push-Location (Join-Path $repository 'apps/comic_translate')
try {
    flutter build apk --no-pub --release --split-per-abi --target-platform ($TargetPlatform -join ',') "--dart-define=CTS_GIT_SHA=$revision"
    if ($LASTEXITCODE -ne 0) { throw 'Android build failed.' }
} finally {
    Pop-Location
}
