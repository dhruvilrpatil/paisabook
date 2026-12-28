# Builds the website, connected to your own Firebase project, into release\web. That folder is
# complete: it can be dropped on https://vercel.com/drop as it is.
#
#     powershell -ExecutionPolicy Bypass -File tool\web_build.ps1 YOUR-PROJECT-ID
#
# It asks Firebase for the settings of the web app of that project, so `npx firebase login`
# has to be done before. It publishes nothing. docs\SHARING.md has all steps.
param(
    [Parameter(Mandatory = $true)][string]$Project,
    # Settings that were saved before, instead of asking Firebase.
    [string]$Settings
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

function Stop-Here([string]$Words) {
    Write-Host $Words -ForegroundColor Red
    exit 1
}

Push-Location $root
try {
    if ($Settings) {
        if (-not (Test-Path -LiteralPath $Settings -PathType Leaf)) { Stop-Here "There is no file $Settings" }
        $app = Get-Content -Raw -Encoding UTF8 -LiteralPath $Settings | ConvertFrom-Json
    } else {
        $answer = (& npx.cmd --no-install firebase apps:sdkconfig WEB --project $Project --json | Out-String)
        $result = $null
        try { $result = $answer | ConvertFrom-Json } catch { }
        if (-not $result -or $result.status -ne 'success') {
            Stop-Here ("Firebase gave no settings for a web app. " + $result.error + "`nRun: npx firebase login`nThen: npx firebase apps:create WEB PaisaBook --project $Project")
        }
        $app = $result.result.sdkConfig
    }
    if ($app.projectId -ne $Project) { Stop-Here "These settings belong to '$($app.projectId)', not to '$Project'." }

    $values = [ordered]@{
        PAISABOOK_ENV                 = 'release'
        PAISABOOK_FIREBASE_PROJECT_ID = $app.projectId
        PAISABOOK_FIREBASE_SENDER_ID  = $app.messagingSenderId
        PAISABOOK_FIREBASE_APP_ID     = $app.appId
        PAISABOOK_FIREBASE_API_KEY    = $app.apiKey
    }
    $missing = $values.Keys | Where-Object { -not $values[$_] }
    if ($missing) { Stop-Here "The settings are not complete. Missing: $($missing -join ', ')" }

    $flutter = if (Test-Path 'C:\dev\flutter') { 'C:\dev\flutter\bin\flutter.bat' } else { 'flutter' }
    # Everything comes from the website itself, and new versions arrive at once.
    $options = @('build', 'web', '--release', '--no-web-resources-cdn', '--output', "$root\build\website")
    foreach ($name in $values.Keys) { $options += "--dart-define=$name=$($values[$name])" }

    Write-Host "Building the website for the project $Project. This takes a few minutes."
    & $flutter @options
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    # Without what only helps to look for mistakes. What an earlier upload with the Vercel
    # command remembers about the project (.vercel) stays.
    $ready = "$root\release\web"
    if (Test-Path -LiteralPath $ready) {
        Get-ChildItem -LiteralPath $ready -Force | Where-Object { $_.Name -ne '.vercel' } | Remove-Item -Recurse -Force
    } else {
        New-Item -ItemType Directory -Path $ready | Out-Null
    }
    Copy-Item "$root\build\website\*" $ready -Recurse
    Get-ChildItem -LiteralPath $ready -Recurse -Force -File |
        Where-Object { $_.Name -like '*.symbols' -or $_.Name -like '*.map' -or $_.Name -eq '.last_build_id' } |
        Remove-Item -Force
    $files = Get-ChildItem -LiteralPath $ready -Recurse -File
    $size = [math]::Round(($files | Measure-Object Length -Sum).Sum / 1MB)
} finally {
    Pop-Location
}
Write-Host ''
Write-Host "Done: $ready ($($files.Count) files, $size MB)" -ForegroundColor Green
Write-Host 'Nothing is online yet. To put it online, either'
Write-Host '  drop that folder on https://vercel.com/drop, or'
Write-Host "  run: npx firebase deploy --only hosting --project $Project"
