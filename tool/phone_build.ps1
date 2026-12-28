# Builds the Android app for real phones, connected to your own Firebase project.
#
#     powershell -ExecutionPolicy Bypass -File tool\phone_build.ps1 "C:\path\to\google-services.json"
#
# The file comes from the Firebase console. docs\SHARING.md says how to get it and what else
# has to be ready. This script only reads it. It sends nothing to the internet.
# With -Release it is signed with your own key from android\key.properties.
param(
    [Parameter(Mandatory = $true)][string]$Settings,
    [switch]$Release
)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$package = ((Get-Content "$root\android\gradle.properties") -match '^paisabook\.applicationId=' -replace '^.*=', '').Trim()

if (-not (Test-Path -LiteralPath $Settings -PathType Leaf)) {
    Write-Host "There is no file $Settings" -ForegroundColor Red
    exit 1
}
$file = Get-Content -Raw -Encoding UTF8 -LiteralPath $Settings | ConvertFrom-Json
$app = @($file.client) | Where-Object {
    $_.client_info.android_client_info.package_name -eq $package
} | Select-Object -First 1
if (-not $app) {
    Write-Host "This file has no Android app with the package name $package. Add one in the Firebase console, then download the file again." -ForegroundColor Red
    exit 1
}
$values = [ordered]@{
    PAISABOOK_ENV                 = if ($Release) { 'release' } else { 'staging' }
    PAISABOOK_FIREBASE_PROJECT_ID = $file.project_info.project_id
    PAISABOOK_FIREBASE_SENDER_ID  = $file.project_info.project_number
    PAISABOOK_FIREBASE_APP_ID     = $app.client_info.mobilesdk_app_id
    PAISABOOK_FIREBASE_API_KEY    = @($app.api_key)[0].current_key
    # The one of the kind 3 is what Google asks for, and there only once it is switched on.
    PAISABOOK_GOOGLE_CLIENT_ID    = (@($app.oauth_client) | Where-Object { $_.client_type -eq 3 } | Select-Object -First 1).client_id
}
$missing = $values.Keys | Where-Object { -not $values[$_] }
if ($missing) {
    Write-Host "The file is not complete. Missing: $($missing -join ', ')" -ForegroundColor Red
    exit 1
}

# Where the tools are on the first development computer. Elsewhere, what is already set counts.
if (Test-Path 'C:\dev\flutter') {
    $env:JAVA_HOME = 'C:\dev\jdk-21.0.13.1+2'
    $env:ANDROID_HOME = 'C:\dev\android-sdk'
    $env:ANDROID_SDK_ROOT = 'C:\dev\android-sdk'
    $env:GRADLE_USER_HOME = 'C:\dev\gradle'
    $flutter = 'C:\dev\flutter\bin\flutter.bat'
} else {
    $flutter = 'flutter'
}

$mode = if ($Release) { 'release' } else { 'profile' }
if ($Release -and -not (Test-Path "$root\android\key.properties")) {
    Write-Host 'There is no android\key.properties, so a release cannot be signed.' -ForegroundColor Red
    exit 1
}
$options = @('build', 'apk', "--$mode", '--target-platform', 'android-arm64,android-arm')
foreach ($name in $values.Keys) { $options += "--dart-define=$name=$($values[$name])" }

Write-Host "Building PaisaBook for the project $($values.PAISABOOK_FIREBASE_PROJECT_ID). This takes a few minutes."
Push-Location $root
try {
    & $flutter @options
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
    Pop-Location
}
Write-Host ''
Write-Host 'Done. Put this file on every phone and open it there:' -ForegroundColor Green
Write-Host "$root\build\app\outputs\flutter-apk\app-$mode.apk"
