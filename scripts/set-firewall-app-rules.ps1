param(
    [Parameter(Mandatory = $true)]
    [string]$Folder,

    [ValidateSet('Block', 'Allow')]
    [string]$Action = 'Block',

    [ValidateSet('Both', 'Inbound', 'Outbound')]
    [string]$Direction = 'Both',

    [ValidateSet('Any', 'Domain', 'Private', 'Public')]
    [string]$Profile = 'Any',

    [switch]$NoRecurse,

    [switch]$VerifyOnly,

    [string]$LogPath
)

$ErrorActionPreference = 'Stop'

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function New-PathToken([string]$Text) {
    $sha1 = [System.Security.Cryptography.SHA1]::Create()
    try {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text.ToLowerInvariant())
        return -join ($sha1.ComputeHash($bytes)[0..3] | ForEach-Object { $_.ToString('x2') })
    } finally {
        $sha1.Dispose()
    }
}

function Add-Log([string]$Message) {
    $script:LogLines.Add(('{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message))
}

function Get-Directions {
    if ($Direction -eq 'Both') {
        return @('Inbound', 'Outbound')
    }
    return @($Direction)
}

function Resolve-LogPath {
    if ($LogPath) {
        return $LogPath
    }

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $candidate = Join-Path (Get-Location) "firewall-app-rules-$stamp.log"
    try {
        $parent = Split-Path -Parent $candidate
        if (-not (Test-Path -LiteralPath $parent)) {
            throw "Log parent does not exist: $parent"
        }
        return $candidate
    } catch {
        return Join-Path $env:TEMP "firewall-app-rules-$stamp.log"
    }
}

$script:LogLines = [System.Collections.Generic.List[string]]::new()
$resolvedLogPath = Resolve-LogPath
$created = 0
$ensured = 0
$verified = 0
$missing = 0

try {
    $resolvedFolder = (Resolve-Path -LiteralPath $Folder).Path
    Add-Log "Folder=$resolvedFolder"
    Add-Log "Action=$Action Direction=$Direction Profile=$Profile NoRecurse=$($NoRecurse.IsPresent) VerifyOnly=$($VerifyOnly.IsPresent)"

    if (-not $VerifyOnly -and -not (Test-IsAdministrator)) {
        throw "Administrator rights are required to create or change Windows Firewall rules. Re-run in an elevated PowerShell session."
    }

    $childParams = @{
        LiteralPath = $resolvedFolder
        Filter = '*.exe'
        File = $true
    }
    if (-not $NoRecurse) {
        $childParams.Recurse = $true
    }

    $programs = @(Get-ChildItem @childParams | Sort-Object FullName)
    $directions = Get-Directions
    Add-Log "Programs=$($programs.Count)"

    foreach ($exe in $programs) {
        $programPath = $exe.FullName
        $token = New-PathToken $programPath

        foreach ($currentDirection in $directions) {
            $matchingRules = @(
                Get-NetFirewallApplicationFilter -ErrorAction SilentlyContinue |
                    Where-Object { $_.Program -ieq $programPath } |
                    Get-NetFirewallRule -ErrorAction SilentlyContinue |
                    Where-Object { $_.Direction -eq $currentDirection -and $_.Action -eq $Action }
            )

            if ($VerifyOnly) {
                $enabledCount = @($matchingRules | Where-Object { $_.Enabled -eq 'True' }).Count
                if ($enabledCount -gt 0) {
                    $verified += $enabledCount
                    Add-Log "Verified $enabledCount enabled $currentDirection $Action rule(s) for $programPath"
                } else {
                    $missing++
                    Add-Log "Missing enabled $currentDirection $Action rule for $programPath"
                }
                continue
            }

            if ($matchingRules.Count -gt 0) {
                $matchingRules | Set-NetFirewallRule -Enabled True -Profile $Profile
                $ensured += $matchingRules.Count
                Add-Log "Ensured $($matchingRules.Count) existing $currentDirection $Action rule(s) for $programPath"
            } else {
                $displayName = "Codex Firewall Apps $Action $currentDirection - $($exe.BaseName) [$token]"
                New-NetFirewallRule `
                    -DisplayName $displayName `
                    -Direction $currentDirection `
                    -Program $programPath `
                    -Action $Action `
                    -Profile $Profile `
                    -Enabled True |
                    Out-Null
                $created++
                Add-Log "Created $currentDirection $Action rule '$displayName' for $programPath"
            }
        }
    }

    Add-Log "Completed. Programs=$($programs.Count); Created=$created; EnsuredExisting=$ensured; Verified=$verified; Missing=$missing"
    $LogLines | Set-Content -LiteralPath $resolvedLogPath -Encoding UTF8

    [pscustomobject]@{
        Folder = $resolvedFolder
        Programs = $programs.Count
        Created = $created
        EnsuredExisting = $ensured
        Verified = $verified
        Missing = $missing
        LogPath = $resolvedLogPath
    } | Format-List
} catch {
    Add-Log "ERROR: $($_.Exception.Message)"
    $LogLines | Set-Content -LiteralPath $resolvedLogPath -Encoding UTF8
    throw
}
