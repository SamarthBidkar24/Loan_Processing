$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$zoweCommand = Get-Command 'zowe.cmd' -ErrorAction SilentlyContinue
if ($null -eq $zoweCommand) {
    $zoweCommand = Get-Command 'zowe' -ErrorAction Stop
}

$targets = @(
    @{ Folder = 'cobol'; DataSet = 'Z86066.SOURCE' },
    @{ Folder = 'jcl'; DataSet = 'Z86066.LOAN.JCL' },
    @{ Folder = 'rexx'; DataSet = 'Z86066.LOAN.REXX' },
    @{ Folder = 'panels'; DataSet = 'Z86066.LOAN.PANELS' }
)

foreach ($target in $targets) {
    $localFolder = Join-Path $projectRoot $target.Folder
    if (-not (Test-Path -LiteralPath $localFolder -PathType Container)) {
        throw "Required folder is missing: $localFolder"
    }

    Write-Host "Uploading $($target.Folder) to $($target.DataSet)"
    $files = Get-ChildItem -LiteralPath $localFolder -File
    foreach ($file in $files) {
        $member = [System.IO.Path]::GetFileNameWithoutExtension(
            $file.Name).ToUpperInvariant()
        if ($target.Folder -eq 'jcl' -and $member -eq 'STATBATCH') {
            $member = 'STATBAT'
        }
        if ($member.Length -gt 8) {
            throw "Member name exceeds 8 characters: $($file.Name)"
        }
        $targetName = "$($target.DataSet)($member)"
        & $zoweCommand.Source files upload file-to-data-set `
            $file.FullName $targetName
        if ($LASTEXITCODE -ne 0) {
            throw "Upload failed for $($file.Name), exit code $LASTEXITCODE"
        }
    }

    Write-Host "Members in $($target.DataSet)"
    & $zoweCommand.Source files list all-members $target.DataSet
    if ($LASTEXITCODE -ne 0) {
        throw "Member listing failed for $($target.DataSet), exit code $LASTEXITCODE"
    }
}

Write-Host 'Upload and member listing completed.'
