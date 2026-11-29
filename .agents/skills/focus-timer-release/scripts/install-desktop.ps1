param(
    [Parameter(Mandatory=$true)][string]$Version,
    [Parameter(Mandatory=$true)][string]$Source,
    [Parameter(Mandatory=$true)][string]$ExpectedHash
)
$ErrorActionPreference = 'Stop'
$desktop = [Environment]::GetFolderPath('Desktop')
$destination = Join-Path $desktop 'focus-timer.exe'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$backupRoot = Join-Path $env:TEMP 'focus-timer-backups'
$backup = Join-Path $backupRoot "focus-timer-$stamp.exe"
$stage = Join-Path $desktop ".focus-timer-$stamp.new"

if ((Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash -ne $ExpectedHash) {
    throw 'Release EXE SHA-256 mismatch'
}
if ((Get-Item -LiteralPath $Source).VersionInfo.ProductVersion -ne $Version) {
    throw 'Unexpected Release EXE version'
}
$oldHash = (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash
if ($oldHash -eq $ExpectedHash) {
    [pscustomobject]@{ Version=$Version; Installed=$destination; SHA256=$oldHash; AlreadyInstalled=$true } | ConvertTo-Json -Compress
    exit 0
}

[void][IO.Directory]::CreateDirectory($backupRoot)
[IO.File]::Copy($Source, $stage)
try {
    if ((Get-FileHash -LiteralPath $stage -Algorithm SHA256).Hash -ne $ExpectedHash) {
        throw 'Staged EXE SHA-256 mismatch'
    }

    [IO.File]::Replace($stage, $destination, $backup)
    $installedHash = (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash
    $backupHash = (Get-FileHash -LiteralPath $backup -Algorithm SHA256).Hash
    if ($installedHash -ne $ExpectedHash -or $backupHash -ne $oldHash) {
        throw 'Installed EXE or backup SHA-256 mismatch'
    }

    [pscustomobject]@{ Version=$Version; Installed=$destination; SHA256=$installedHash; Backup=$backup } | ConvertTo-Json -Compress
} finally {
    if ([IO.File]::Exists($stage)) { [IO.File]::Delete($stage) }
}
