<#
.SYNOPSIS
Batch-run LTspice schematics/netlists and summarize .log measurements/errors.

.EXAMPLE
.\scripts\run-ltspice.ps1 -Input .\examples\rc-lowpass.cir

.EXAMPLE
.\scripts\run-ltspice.ps1 -Input "D:\LTSpicefile\*.asc"

.EXAMPLE
.\scripts\run-ltspice.ps1 -Config .\ltspice-workflow.config.json
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [Alias("Input")]
    [string[]]$InputPath = @(),

    [string]$Config = "",

    [string]$LtspiceExe = "",

    [string]$WorkspaceDir = "",

    [string]$OutDir = "",

    [System.Nullable[bool]]$SafeCopy = $null,

    [switch]$Recurse
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ScriptRoot = if ($PSScriptRoot) {
    $PSScriptRoot
} else {
    Split-Path -Parent $MyInvocation.MyCommand.Path
}
$RepoRoot = Split-Path -Parent $ScriptRoot

function Write-Info {
    param([string]$Message)
    Write-Host "[run-ltspice] $Message"
}

function Write-SetupHelp {
    param(
        [string]$ConfigPath,
        [string]$LtspicePath,
        [string]$WorkspacePath
    )

    Write-Host ""
    Write-Host "Configuration"
    Write-Host "  Config:    $ConfigPath"
    Write-Host "  LTspice:   $LtspicePath"
    Write-Host "  Workspace: $WorkspacePath"
    Write-Host ""
    Write-Host "Try:"
    Write-Host "  .\scripts\run-ltspice.ps1 -Input .\examples\rc-lowpass.cir"
    Write-Host "  .\scripts\run-ltspice.ps1 -Input `"C:\path\to\*.asc`""
}

function Get-JsonPropertyValue {
    param(
        [object]$Object,
        [string]$Name
    )

    if ($null -eq $Object) {
        return $null
    }

    $property = $Object.PSObject.Properties[$Name]
    if ($property) {
        return $property.Value
    }

    return $null
}

function Resolve-ConfiguredPath {
    param(
        [string]$Path,
        [string]$BaseDir
    )

    if (-not $Path) {
        return ""
    }

    $expanded = [System.Environment]::ExpandEnvironmentVariables($Path)
    if ([System.IO.Path]::IsPathRooted($expanded)) {
        return $expanded
    }

    return Join-Path $BaseDir $expanded
}

function Read-WorkflowConfig {
    param([string]$ConfigPath)

    if (-not (Test-Path -LiteralPath $ConfigPath -PathType Leaf)) {
        Write-Warning "Config file was not found: $ConfigPath"
        return $null
    }

    try {
        return Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
    } catch {
        throw "Could not parse config JSON '$ConfigPath': $($_.Exception.Message)"
    }
}

function Find-ExistingPath {
    param(
        [string[]]$Candidates,
        [string]$BaseDir
    )

    foreach ($candidate in $Candidates) {
        if (-not $candidate) {
            continue
        }

        $resolved = Resolve-ConfiguredPath -Path $candidate -BaseDir $BaseDir
        if (Test-Path -LiteralPath $resolved -PathType Leaf) {
            return $resolved
        }
    }

    return ""
}

function Resolve-LTspiceExecutable {
    param(
        [string]$Override,
        [object]$ConfigObject,
        [string]$BaseDir
    )

    if ($Override) {
        $resolvedOverride = Resolve-ConfiguredPath -Path $Override -BaseDir $BaseDir
        if (Test-Path -LiteralPath $resolvedOverride -PathType Leaf) {
            return $resolvedOverride
        }
        throw "LTspice executable was not found from -LtspiceExe: $resolvedOverride"
    }

    $configured = Get-JsonPropertyValue -Object $ConfigObject -Name "ltspiceExe"
    $candidates = @(
        $env:LTSPICE_EXE,
        $configured,
        "%LOCALAPPDATA%\Programs\ADI\LTspice\LTspice.exe",
        "%LOCALAPPDATA%\LTspice\LTspice.exe",
        "C:\Program Files\ADI\LTspice\LTspice.exe",
        "C:\Program Files\LTC\LTspiceXVII\XVIIx64.exe",
        "D:\Apps\LTspice\LTspice.exe"
    )

    $found = Find-ExistingPath -Candidates $candidates -BaseDir $BaseDir
    if ($found) {
        return $found
    }

    throw @"
LTspice executable was not found.

Set one of:
  - The ltspiceExe value in ltspice-workflow.config.json
  - The LTSPICE_EXE environment variable
  - The -LtspiceExe command parameter
"@
}

function Test-GlobPattern {
    param([string]$Path)
    return $Path.IndexOfAny([char[]]"*?[]") -ge 0
}

function Convert-ToSafeName {
    param([string]$Name)
    $invalid = [System.IO.Path]::GetInvalidFileNameChars()
    $chars = $Name.ToCharArray() | ForEach-Object {
        if ($invalid -contains $_) { "_" } else { $_ }
    }
    return -join $chars
}

function Resolve-InputFiles {
    param(
        [string[]]$Specs,
        [switch]$Recurse
    )

    $found = New-Object System.Collections.Generic.List[string]

    foreach ($spec in $Specs) {
        if (Test-GlobPattern $spec) {
            $items = Get-ChildItem -Path $spec -File -Recurse:$Recurse -ErrorAction SilentlyContinue |
                Where-Object { $_.Extension -in ".asc", ".cir" }
            foreach ($item in $items) {
                $found.Add($item.FullName)
            }
            continue
        }

        if (Test-Path -LiteralPath $spec -PathType Container) {
            $items = Get-ChildItem -LiteralPath $spec -File -Recurse:$Recurse |
                Where-Object { $_.Extension -in ".asc", ".cir" }
            foreach ($item in $items) {
                $found.Add($item.FullName)
            }
            continue
        }

        if (Test-Path -LiteralPath $spec -PathType Leaf) {
            $item = Get-Item -LiteralPath $spec
            if ($item.Extension -in ".asc", ".cir") {
                $found.Add($item.FullName)
            } else {
                Write-Warning "Skipping unsupported input '$spec'. Only .asc and .cir are supported."
            }
            continue
        }

        throw "Input path was not found: $spec"
    }

    return $found | Sort-Object -Unique
}

function Copy-RelativeIncludes {
    param(
        [string]$SourceFile,
        [string]$RunDir
    )

    $sourceDir = Split-Path -Parent $SourceFile
    $copied = New-Object System.Collections.Generic.List[string]

    $content = Get-Content -LiteralPath $SourceFile -Raw -ErrorAction SilentlyContinue
    if (-not $content) {
        return $copied
    }

    $matches = [regex]::Matches(
        $content,
        '(?im)(?:^|\s|!|\\n)\.(?:include|inc|lib)\s+(?:"([^"]+)"|([^\s]+))'
    )

    foreach ($match in $matches) {
        $includePath = $match.Groups[1].Value
        if (-not $includePath) {
            $includePath = $match.Groups[2].Value
        }
        if (-not $includePath) {
            continue
        }
        if ([System.IO.Path]::IsPathRooted($includePath)) {
            continue
        }

        $absoluteInclude = Join-Path $sourceDir $includePath
        if (-not (Test-Path -LiteralPath $absoluteInclude -PathType Leaf)) {
            continue
        }

        $targetInclude = Join-Path $RunDir $includePath
        $targetDir = Split-Path -Parent $targetInclude
        if ($targetDir -and -not (Test-Path -LiteralPath $targetDir)) {
            New-Item -ItemType Directory -Path $targetDir | Out-Null
        }
        Copy-Item -LiteralPath $absoluteInclude -Destination $targetInclude -Force
        $copied.Add($targetInclude)
    }

    return $copied
}

function Invoke-LTspice {
    param(
        [string]$Executable,
        [string[]]$Arguments,
        [string]$WorkingDirectory
    )

    $process = Start-Process `
        -FilePath $Executable `
        -ArgumentList $Arguments `
        -WorkingDirectory $WorkingDirectory `
        -WindowStyle Hidden `
        -Wait `
        -PassThru

    return $process.ExitCode
}

function Get-LogPath {
    param([string]$InputPath)

    $dir = Split-Path -Parent $InputPath
    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($InputPath)
    $preferred = Join-Path $dir "$baseName.log"
    if (Test-Path -LiteralPath $preferred -PathType Leaf) {
        return $preferred
    }

    $latest = Get-ChildItem -LiteralPath $dir -File -Filter "*.log" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if ($latest) {
        return $latest.FullName
    }

    return $preferred
}

function ConvertTo-MeasurementValue {
    param([string]$ValueText)

    if (-not $ValueText) {
        return $null
    }

    $trimmed = $ValueText.Trim()
    $number = 0.0
    if ([double]::TryParse(
            $trimmed,
            [System.Globalization.NumberStyles]::Float,
            [System.Globalization.CultureInfo]::InvariantCulture,
            [ref]$number
        )) {
        return $number
    }

    return $trimmed
}

function Get-ExpectedMeasurementNames {
    param([string]$InputPath)

    $names = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)
    $content = Get-Content -LiteralPath $InputPath -Raw -ErrorAction SilentlyContinue
    if (-not $content) {
        return @()
    }

    $analysisKeywords = @("ac", "dc", "op", "tran", "noise", "tf")
    $matches = [regex]::Matches($content, '(?im)(?:^|\s|!)\.meas(?:ure)?\s+(?<rest>[^\r\n]+)')

    foreach ($match in $matches) {
        $rest = $match.Groups["rest"].Value.Trim()
        if (-not $rest) {
            continue
        }

        $tokens = $rest -split '\s+'
        if ($tokens.Count -eq 0) {
            continue
        }

        $nameIndex = 0
        if ($analysisKeywords -contains $tokens[0].ToLowerInvariant()) {
            $nameIndex = 1
        }

        if ($tokens.Count -gt $nameIndex) {
            [void]$names.Add($tokens[$nameIndex].Trim('"'))
        }
    }

    $result = foreach ($name in $names) {
        $name
    }
    return @($result)
}

function Parse-LTspiceLog {
    param(
        [string]$LogPath,
        [string[]]$ExpectedMeasurements = @()
    )

    $measurements = New-Object System.Collections.Generic.List[object]
    $errors = New-Object System.Collections.Generic.List[string]
    $warnings = New-Object System.Collections.Generic.List[string]
    $expected = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($measurementName in $ExpectedMeasurements) {
        [void]$expected.Add($measurementName)
    }

    if (-not (Test-Path -LiteralPath $LogPath -PathType Leaf)) {
        return [pscustomobject]@{
            Status       = "ERROR"
            Measurements = @()
            Errors       = @("Log file was not produced: $LogPath")
            Warnings     = @()
        }
    }

    $lines = Get-Content -LiteralPath $LogPath

    $errorPattern = '(?i)(^|\b)(error|fatal|undefined model|singular|gmin stepping failed|source stepping failed|timestep too small|trouble|cannot open|could not open|failed to find \.op point|syntax error|unknown subckt)'
    $warningPattern = '(?i)(^|\b)(warning|less than two connections|floating node|no analysis request|questionable)'

    foreach ($line in $lines) {
        $trimmed = $line.Trim()
        if (-not $trimmed) {
            continue
        }

        if ($trimmed -match $errorPattern) {
            $errors.Add($trimmed)
        } elseif ($trimmed -match $warningPattern) {
            $warnings.Add($trimmed)
        }

        if ($trimmed -match '^(?<name>[A-Za-z_][A-Za-z0-9_.$-]*)\s*:\s*(?<expr>.+)$') {
            $name = $Matches.name
            if ($expected.Count -eq 0 -or -not $expected.Contains($name)) {
                continue
            }

            $expr = $Matches.expr.Trim()

            if ($expr -match '^(?<left>[^=]+)=\s*\((?<value>[+-]?(?:(?:\d+(?:\.\d*)?)|(?:\.\d+))(?:[eE][+-]?\d+)?)(?<inside>[^)]*)\)(?<rest>.*)$') {
                $details = ("{0} {1}" -f $Matches.inside.Trim(), $Matches.rest.Trim()).Trim()
                $measurements.Add([pscustomobject]@{
                    Name       = $name
                    Expression = $Matches.left.Trim()
                    Value      = ConvertTo-MeasurementValue $Matches.value
                    Details    = $details
                    Raw        = $expr
                })
                continue
            }

            if ($expr -match '^(?<left>[^=]+)=\s*(?<value>[+-]?(?:(?:\d+(?:\.\d*)?)|(?:\.\d+))(?:[eE][+-]?\d+)?)(?<rest>.*)$') {
                $measurements.Add([pscustomobject]@{
                    Name       = $name
                    Expression = $Matches.left.Trim()
                    Value      = ConvertTo-MeasurementValue $Matches.value
                    Details    = $Matches.rest.Trim()
                    Raw        = $expr
                })
                continue
            }

            if ($expr -match '^(?<value>[+-]?(?:(?:\d+(?:\.\d*)?)|(?:\.\d+))(?:[eE][+-]?\d+)?)(?<rest>.*)$') {
                $measurements.Add([pscustomobject]@{
                    Name       = $name
                    Expression = $null
                    Value      = ConvertTo-MeasurementValue $Matches.value
                    Details    = $Matches.rest.Trim()
                    Raw        = $expr
                })
                continue
            }

            $measurements.Add([pscustomobject]@{
                Name       = $name
                Expression = $null
                Value      = $expr
                Details    = ""
                Raw        = $expr
            })
        }
    }

    $status = "OK"
    if ($errors.Count -gt 0) {
        $status = "ERROR"
    } elseif ($warnings.Count -gt 0) {
        $status = "WARNING"
    }

    return [pscustomobject]@{
        Status       = $status
        Measurements = @($measurements.ToArray())
        Errors       = @($errors.ToArray())
        Warnings     = @($warnings.ToArray())
    }
}

function Run-OneInput {
    param(
        [string]$SourceFile,
        [string]$Executable,
        [string]$BatchRoot,
        [bool]$SafeCopyEnabled,
        [int]$Index
    )

    $sourceItem = Get-Item -LiteralPath $SourceFile
    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($sourceItem.Name)
    $extension = $sourceItem.Extension.ToLowerInvariant()

    if ($SafeCopyEnabled) {
        $runName = "{0:000}-{1}" -f $Index, (Convert-ToSafeName $baseName)
        $runDir = Join-Path $BatchRoot $runName
        New-Item -ItemType Directory -Path $runDir -Force | Out-Null
        $workingInput = Join-Path $runDir $sourceItem.Name
        Copy-Item -LiteralPath $sourceItem.FullName -Destination $workingInput -Force
        $copiedIncludes = @(Copy-RelativeIncludes -SourceFile $sourceItem.FullName -RunDir $runDir)
    } else {
        $runDir = $sourceItem.DirectoryName
        $workingInput = $sourceItem.FullName
        $copiedIncludes = @()
    }

    $exitCode = $null
    $fallbackUsed = $false
    $messages = New-Object System.Collections.Generic.List[string]

    try {
        $exitCode = Invoke-LTspice -Executable $Executable -Arguments @("-b", $workingInput) -WorkingDirectory $runDir
    } catch {
        $messages.Add("LTspice batch run failed to start: $($_.Exception.Message)")
    }

    $logPath = Get-LogPath -InputPath $workingInput

    if ($extension -eq ".asc" -and -not (Test-Path -LiteralPath $logPath -PathType Leaf)) {
        $fallbackUsed = $true
        try {
            [void](Invoke-LTspice -Executable $Executable -Arguments @("-netlist", $workingInput) -WorkingDirectory $runDir)
            $netlistPath = Join-Path $runDir "$baseName.net"
            if (Test-Path -LiteralPath $netlistPath -PathType Leaf) {
                $exitCode = Invoke-LTspice -Executable $Executable -Arguments @("-b", $netlistPath) -WorkingDirectory $runDir
                $logPath = Get-LogPath -InputPath $netlistPath
            } else {
                $messages.Add("ASC netlist fallback did not produce: $netlistPath")
            }
        } catch {
            $messages.Add("ASC netlist fallback failed: $($_.Exception.Message)")
        }
    }

    $expectedMeasurements = @(Get-ExpectedMeasurementNames -InputPath $workingInput)
    $parsed = Parse-LTspiceLog -LogPath $logPath -ExpectedMeasurements $expectedMeasurements
    $errors = New-Object System.Collections.Generic.List[string]
    foreach ($errorLine in $parsed.Errors) {
        $errors.Add($errorLine)
    }
    foreach ($message in $messages) {
        $errors.Add($message)
    }

    $status = $parsed.Status
    if ($errors.Count -gt 0) {
        $status = "ERROR"
    }

    return [pscustomobject]@{
        Input          = $sourceItem.FullName
        WorkingInput   = $workingInput
        RunDir         = $runDir
        LogPath        = $logPath
        ExitCode       = $exitCode
        Status         = $status
        FallbackUsed   = $fallbackUsed
        CopiedIncludes = @($copiedIncludes)
        Measurements   = @($parsed.Measurements)
        Errors         = @($errors.ToArray())
        Warnings       = @($parsed.Warnings)
    }
}

if (-not $Config) {
    $Config = Join-Path $RepoRoot "ltspice-workflow.config.json"
}
$resolvedConfig = Resolve-ConfiguredPath -Path $Config -BaseDir $RepoRoot
$workflowConfig = Read-WorkflowConfig -ConfigPath $resolvedConfig

$resolvedLtspiceExe = Resolve-LTspiceExecutable -Override $LtspiceExe -ConfigObject $workflowConfig -BaseDir $RepoRoot

$configuredWorkspace = Get-JsonPropertyValue -Object $workflowConfig -Name "workspaceDir"
if ($WorkspaceDir) {
    $resolvedWorkspace = Resolve-ConfiguredPath -Path $WorkspaceDir -BaseDir $RepoRoot
} elseif ($configuredWorkspace) {
    $resolvedWorkspace = Resolve-ConfiguredPath -Path $configuredWorkspace -BaseDir $RepoRoot
} else {
    $resolvedWorkspace = "D:\LTSpicefile"
}

$configuredOutDir = Get-JsonPropertyValue -Object $workflowConfig -Name "defaultOutputDir"
if ($OutDir) {
    $resolvedOutDir = Resolve-ConfiguredPath -Path $OutDir -BaseDir $RepoRoot
} elseif ($configuredOutDir) {
    $resolvedOutDir = Resolve-ConfiguredPath -Path $configuredOutDir -BaseDir $RepoRoot
} else {
    $resolvedOutDir = Join-Path $resolvedWorkspace "runs"
}

$configuredSafeCopy = Get-JsonPropertyValue -Object $workflowConfig -Name "safeCopy"
if ($PSBoundParameters.ContainsKey("SafeCopy")) {
    $resolvedSafeCopy = [bool]$SafeCopy
} elseif ($null -ne $configuredSafeCopy) {
    $resolvedSafeCopy = [bool]$configuredSafeCopy
} else {
    $resolvedSafeCopy = $true
}

$preferredCircuitFormat = Get-JsonPropertyValue -Object $workflowConfig -Name "preferredCircuitFormat"
if (-not $preferredCircuitFormat) {
    $preferredCircuitFormat = "cir"
}

Write-Info "LTspice: $resolvedLtspiceExe"
Write-Info "Config: $resolvedConfig"
Write-Info "Workspace: $resolvedWorkspace"
Write-Info "SafeCopy: $resolvedSafeCopy"

if (-not $InputPath -or $InputPath.Count -eq 0) {
    Write-SetupHelp -ConfigPath $resolvedConfig -LtspicePath $resolvedLtspiceExe -WorkspacePath $resolvedWorkspace
    exit 0
}

$inputFiles = @(Resolve-InputFiles -Specs $InputPath -Recurse:$Recurse)
if ($inputFiles.Count -eq 0) {
    throw "No .asc or .cir inputs were found."
}

$batchStamp = "{0}-{1}" -f (Get-Date -Format "yyyyMMdd-HHmmss-fff"), $PID
$batchRoot = Join-Path $resolvedOutDir $batchStamp
New-Item -ItemType Directory -Path $batchRoot -Force | Out-Null

Write-Info "Inputs: $($inputFiles.Count)"
Write-Info "Output: $batchRoot"

$results = @()
$index = 1
foreach ($file in $inputFiles) {
    Write-Info "Running $file"
    $result = Run-OneInput -SourceFile $file -Executable $resolvedLtspiceExe -BatchRoot $batchRoot -SafeCopyEnabled:$resolvedSafeCopy -Index $index
    $results += $result
    $index++
}

$summaryPath = Join-Path $batchRoot "summary.json"
$summary = [pscustomobject]@{
    GeneratedAt            = (Get-Date).ToString("o")
    LtspiceExe             = (Resolve-Path -LiteralPath $resolvedLtspiceExe).Path
    Config                 = $resolvedConfig
    WorkspaceDir           = $resolvedWorkspace
    SafeCopy               = $resolvedSafeCopy
    PreferredCircuitFormat = $preferredCircuitFormat
    OutDir                 = $batchRoot
    Results                = @($results)
}
$summary | ConvertTo-Json -Depth 8 | Set-Content -Path $summaryPath -Encoding UTF8

Write-Host ""
Write-Host "Simulation summary"
$results |
    Select-Object Status, ExitCode, @{Name = "Input"; Expression = { Split-Path -Leaf $_.Input } }, LogPath |
    Format-Table -AutoSize

$measurementRows = foreach ($result in $results) {
    foreach ($measurement in $result.Measurements) {
        [pscustomobject]@{
            Input       = Split-Path -Leaf $result.Input
            Status      = $result.Status
            Measurement = $measurement.Name
            Value       = $measurement.Value
            Expression  = $measurement.Expression
            Details     = $measurement.Details
        }
    }
}

if ($measurementRows) {
    Write-Host ""
    Write-Host "Measurements"
    $measurementRows | Format-Table -AutoSize
}

$problemRows = foreach ($result in $results) {
    foreach ($errorLine in $result.Errors) {
        [pscustomobject]@{ Input = Split-Path -Leaf $result.Input; Level = "ERROR"; Message = $errorLine }
    }
    foreach ($warningLine in $result.Warnings) {
        [pscustomobject]@{ Input = Split-Path -Leaf $result.Input; Level = "WARNING"; Message = $warningLine }
    }
}

if ($problemRows) {
    Write-Host ""
    Write-Host "Errors and warnings"
    $problemRows | Format-Table -Wrap -AutoSize
}

Write-Host ""
Write-Info "Wrote $summaryPath"

if (@($results | Where-Object { $_.Status -eq "ERROR" }).Count -gt 0) {
    exit 1
}

exit 0
