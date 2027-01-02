<# : batch portion
@echo off
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((Get-Content -LiteralPath '%~f0' -Raw)))"
pause
exit /b
#>
<#
  Makes the Google Play UPLOAD KEY for Evo Roguelike, once, on this PC.

  Google Play signs the app for players with its own key (Play App Signing).
  You sign each upload with this upload key, so Google knows it is you.
  GitHub builds the Play file (AAB) for you once it has the key as 3 secrets.

  What it does:
    1. Finds keytool (part of Java, installed by setup_android_windows.bat).
    2. Makes %USERPROFILE%\EvoRoguelike-upload-key\upload.keystore
       with a long random password. It never overwrites an existing key.
    3. Writes the 3 secret values into text files in that folder, copies the
       first one to the clipboard and opens the GitHub secrets page.

  KEEP THAT FOLDER SAFE (copy it to a USB stick or cloud drive).
  Never put it in the game folder or commit it. If it is ever lost, Google
  can reset the upload key from Play Console, but it takes a few days.
#>

$ErrorActionPreference = 'Stop'
$Dir   = Join-Path $env:USERPROFILE 'EvoRoguelike-upload-key'
$Store = Join-Path $Dir 'upload.keystore'
$Alias = 'upload'
$SecretsUrl = 'https://github.com/kurosatto/Game/settings/secrets/actions'

function Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }

# --- 1. keytool -------------------------------------------------------------
Step 'Looking for keytool (Java)'
$keytool = $null
if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME 'bin\keytool.exe'))) {
    $keytool = Join-Path $env:JAVA_HOME 'bin\keytool.exe'
}
if (-not $keytool) {
    $cmd = Get-Command keytool.exe -ErrorAction SilentlyContinue
    if ($cmd) { $keytool = $cmd.Source }
}
if (-not $keytool) {
    $roots = @("$env:ProgramFiles\Eclipse Adoptium", "$env:ProgramFiles\Java",
               "$env:ProgramFiles\Android\Android Studio\jbr", "$env:ProgramFiles\Microsoft")
    foreach ($r in $roots) {
        if (Test-Path $r) {
            $hit = Get-ChildItem $r -Recurse -Filter keytool.exe -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($hit) { $keytool = $hit.FullName; break }
        }
    }
}
if (-not $keytool) {
    Write-Host 'keytool not found. Run tools\android\setup_android_windows.bat first (it installs Java 17), then run this again.' -ForegroundColor Red
    return
}
Write-Host "Using $keytool"

# --- 2. the key ---------------------------------------------------------------
New-Item -ItemType Directory -Force -Path $Dir | Out-Null
$PassFile = Join-Path $Dir 'ANDROID_KEYSTORE_PASSWORD.txt'
if (Test-Path $Store) {
    Step 'An upload key already exists, keeping it'
    if (-not (Test-Path $PassFile)) {
        Write-Host "Its password file is missing ($PassFile). Find the password or delete the folder to start over." -ForegroundColor Red
        return
    }
    $Pass = (Get-Content $PassFile -Raw).Trim()
} else {
    Step 'Making a new upload key'
    $bytes = New-Object byte[] 24
    [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    $Pass = -join ($bytes | ForEach-Object { $_.ToString('x2') })
    & $keytool -genkeypair -keystore $Store -storetype PKCS12 -alias $Alias `
        -keyalg RSA -keysize 2048 -validity 10000 `
        -storepass $Pass -keypass $Pass -dname 'CN=Evo Roguelike upload key'
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $Store)) {
        Write-Host 'keytool failed, see the message above.' -ForegroundColor Red
        return
    }
    Set-Content -Path $PassFile -Value $Pass -NoNewline
}

# --- 3. the 3 secrets ---------------------------------------------------------
$B64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($Store))
Set-Content -Path (Join-Path $Dir 'ANDROID_KEYSTORE_BASE64.txt') -Value $B64 -NoNewline
Set-Content -Path (Join-Path $Dir 'ANDROID_KEYSTORE_ALIAS.txt') -Value $Alias -NoNewline
Set-Clipboard -Value $B64

Step 'Done. Now add 3 secrets on GitHub'
Write-Host @"
The GitHub page "Actions secrets" is opening. Click "New repository secret" 3 times:

  Name: ANDROID_KEYSTORE_BASE64    Value: already on your clipboard, just paste
                                   (also in ANDROID_KEYSTORE_BASE64.txt)
  Name: ANDROID_KEYSTORE_ALIAS     Value: upload
  Name: ANDROID_KEYSTORE_PASSWORD  Value: the text in ANDROID_KEYSTORE_PASSWORD.txt

The files are in: $Dir
Back that folder up somewhere safe. Never put it in the game folder.

Then, on GitHub, open Actions > Android build > Run workflow. The Play file
EvoRoguelike.aab appears under that run's Artifacts.
"@
Start-Process $SecretsUrl
Start-Process explorer.exe $Dir
