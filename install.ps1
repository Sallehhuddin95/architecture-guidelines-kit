[CmdletBinding()]
param(
    [string]$SourceRepo = "Sallehhuddin95/architecture-guidelines-kit",
    [string]$Branch = "main",
    [string]$TargetPath = ".",
    [switch]$Update,
    [switch]$Overwrite,
    [switch]$NoOverwrite
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ConfigFileName = ".guidelines-kit.json"

function Test-InstallerSourceRoot {
    param([string]$Path)

    return (
        (Test-Path -LiteralPath (Join-Path $Path "CONSTITUTION.md")) -and
        (Test-Path -LiteralPath (Join-Path $Path "docs")) -and
        (Test-Path -LiteralPath (Join-Path $Path "specs"))
    )
}

function Write-Section {
    param([string]$Message)

    Write-Host ""
    Write-Host $Message -ForegroundColor Cyan
}

function Get-ConfigProperty {
    param(
        [object]$Config,
        [string]$Name,
        [object]$Default = $null
    )

    if ($null -eq $Config) {
        return $Default
    }

    $prop = $Config.PSObject.Properties[$Name]
    if ($null -eq $prop -or $null -eq $prop.Value) {
        return $Default
    }

    return $prop.Value
}

function ConvertTo-StringArray {
    param([object]$Value)

    $result = @()
    if ($null -eq $Value) {
        return $result
    }

    foreach ($item in @($Value)) {
        $text = [string]$item
        if (-not [string]::IsNullOrWhiteSpace($text)) {
            $trimmed = $text.Trim()
            if ($result -notcontains $trimmed) {
                $result += $trimmed
            }
        }
    }

    return $result
}

function Read-KitConfig {
    param([string]$TargetRoot)

    $configPath = Join-Path $TargetRoot $ConfigFileName
    if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
        return $null
    }

    try {
        $rawText = [System.IO.File]::ReadAllText($configPath, [System.Text.Encoding]::UTF8)
        $parsed = $rawText | ConvertFrom-Json
        if ($null -eq $parsed) {
            return $null
        }

        return @{
            SourceRepo         = [string](Get-ConfigProperty -Config $parsed -Name "sourceRepo" -Default "")
            Branch             = [string](Get-ConfigProperty -Config $parsed -Name "branch" -Default "")
            SourceCommit       = [string](Get-ConfigProperty -Config $parsed -Name "sourceCommit" -Default "")
            InstallMode        = [string](Get-ConfigProperty -Config $parsed -Name "installMode" -Default "existing")
            ProjectType        = [string](Get-ConfigProperty -Config $parsed -Name "projectType" -Default "generic")
            FrontendFrameworks = @(ConvertTo-StringArray -Value (Get-ConfigProperty -Config $parsed -Name "frontendFrameworks" -Default @()))
            BackendFrameworks  = @(ConvertTo-StringArray -Value (Get-ConfigProperty -Config $parsed -Name "backendFrameworks" -Default @()))
            SetupLevel         = [string](Get-ConfigProperty -Config $parsed -Name "setupLevel" -Default "minimal")
            IncludeAgents      = [bool](Get-ConfigProperty -Config $parsed -Name "includeAgents" -Default $false)
            IncludeWorkflow    = [bool](Get-ConfigProperty -Config $parsed -Name "includeWorkflow" -Default $false)
            IncludeSpecs       = [bool](Get-ConfigProperty -Config $parsed -Name "includeSpecs" -Default $true)
            IncludeMobile      = [bool](Get-ConfigProperty -Config $parsed -Name "includeMobile" -Default $false)
            IncludeAdrStarters = [bool](Get-ConfigProperty -Config $parsed -Name "includeAdrStarters" -Default $false)
        }
    }
    catch {
        Write-Host ("Warning: Could not parse {0} ({1}). Falling back to interactive setup." -f $ConfigFileName, $_.Exception.Message) -ForegroundColor DarkYellow
        return $null
    }
}

function Format-JsonString {
    param([string]$Value)

    if ($null -eq $Value) {
        return '""'
    }

    $escaped = $Value.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n').Replace("`t", '\t')
    return ('"{0}"' -f $escaped)
}

function Format-JsonStringArray {
    param([object[]]$Items)

    $normalized = @(ConvertTo-StringArray -Value $Items)
    if (@($normalized).Count -eq 0) {
        return "[]"
    }

    $parts = @()
    foreach ($item in $normalized) {
        $parts += (Format-JsonString -Value $item)
    }

    return ("[{0}]" -f ($parts -join ", "))
}

function Write-KitConfig {
    param(
        [string]$TargetRoot,
        [hashtable]$Config
    )

    $configPath = Join-Path $TargetRoot $ConfigFileName
    $lines = @(
        "{",
        ('  "schemaVersion": 1,'),
        ('  "sourceRepo": {0},' -f (Format-JsonString -Value ([string]$Config.SourceRepo))),
        ('  "branch": {0},' -f (Format-JsonString -Value ([string]$Config.Branch))),
        ('  "sourceCommit": {0},' -f (Format-JsonString -Value ([string]$Config.SourceCommit))),
        ('  "installMode": {0},' -f (Format-JsonString -Value ([string]$Config.InstallMode))),
        ('  "projectType": {0},' -f (Format-JsonString -Value ([string]$Config.ProjectType))),
        ('  "frontendFrameworks": {0},' -f (Format-JsonStringArray -Items @($Config.FrontendFrameworks))),
        ('  "backendFrameworks": {0},' -f (Format-JsonStringArray -Items @($Config.BackendFrameworks))),
        ('  "setupLevel": {0},' -f (Format-JsonString -Value ([string]$Config.SetupLevel))),
        ('  "includeAgents": {0},' -f $(if ([bool]$Config.IncludeAgents) { "true" } else { "false" })),
        ('  "includeWorkflow": {0},' -f $(if ([bool]$Config.IncludeWorkflow) { "true" } else { "false" })),
        ('  "includeSpecs": {0},' -f $(if ([bool]$Config.IncludeSpecs) { "true" } else { "false" })),
        ('  "includeMobile": {0},' -f $(if ([bool]$Config.IncludeMobile) { "true" } else { "false" })),
        ('  "includeAdrStarters": {0}' -f $(if ([bool]$Config.IncludeAdrStarters) { "true" } else { "false" })),
        "}"
    )

    $json = ($lines -join "`n") + "`n"
    [System.IO.File]::WriteAllText($configPath, $json, [System.Text.UTF8Encoding]::new($false))
}

function Show-KitConfigSummary {
    param([hashtable]$Config)

    $stacks = @()
    if (@($Config.FrontendFrameworks).Count -gt 0) {
        $stacks += ("frontend: " + (@($Config.FrontendFrameworks) -join ", "))
    }
    if (@($Config.BackendFrameworks).Count -gt 0) {
        $stacks += ("backend: " + (@($Config.BackendFrameworks) -join ", "))
    }
    $stackText = if (@($stacks).Count -gt 0) { " (" + ($stacks -join "; ") + ")" } else { "" }

    Write-Host ""
    Write-Host ("Found saved configuration in {0}:" -f $ConfigFileName) -ForegroundColor Cyan
    Write-Host ("  Project: {0}{1} | Level: {2}" -f $Config.ProjectType, $stackText, $Config.SetupLevel)
    Write-Host ("  Modules: agents={0}, workflow={1}, specs={2}, mobile={3}, adrStarters={4}" -f `
        $(if ($Config.IncludeAgents) { "yes" } else { "no" }), `
        $(if ($Config.IncludeWorkflow) { "yes" } else { "no" }), `
        $(if ($Config.IncludeSpecs) { "yes" } else { "no" }), `
        $(if ($Config.IncludeMobile) { "yes" } else { "no" }), `
        $(if ($Config.IncludeAdrStarters) { "yes" } else { "no" }))
    if (-not [string]::IsNullOrWhiteSpace($Config.SourceCommit)) {
        $shortSha = $Config.SourceCommit.Substring(0, [Math]::Min(7, $Config.SourceCommit.Length))
        Write-Host ("  Source:  {0}@{1} (last synced: {2})" -f $Config.SourceRepo, $Config.Branch, $shortSha)
    }
}

function Read-Choice {
    param(
        [string]$Prompt,
        [object[]]$Options,
        [string]$DefaultKey
    )

    $defaultDisplay = $DefaultKey
    for ($index = 0; $index -lt $Options.Count; $index++) {
        if ($Options[$index].Key -eq $DefaultKey) {
            $defaultDisplay = [string]($index + 1)
            break
        }
    }

    while ($true) {
        Write-Host ""
        Write-Host $Prompt -ForegroundColor Yellow

        for ($index = 0; $index -lt $Options.Count; $index++) {
            $option = $Options[$index]
            Write-Host ("{0}. {1}" -f ($index + 1), $option.Label)
        }

        $raw = Read-Host ("Choose 1-{0} [{1}]" -f $Options.Count, $defaultDisplay)

        if ([string]::IsNullOrWhiteSpace($raw)) {
            $raw = $defaultDisplay
        }

        if ($raw -match '^\d+$') {
            $numericIndex = [int]$raw - 1
            if ($numericIndex -ge 0 -and $numericIndex -lt $Options.Count) {
                return $Options[$numericIndex].Key
            }
        }

        foreach ($option in $Options) {
            if ($raw -eq $option.Key) {
                return $option.Key
            }
        }

        Write-Host "Invalid choice. Try again." -ForegroundColor Red
    }
}

function Read-MultiChoice {
    param(
        [string]$Prompt,
        [object[]]$Options,
        [string[]]$DefaultKeys = @()
    )

    $defaultNumbers = @()
    foreach ($key in @($DefaultKeys)) {
        for ($index = 0; $index -lt $Options.Count; $index++) {
            if ($Options[$index].Key -eq $key) {
                $defaultNumbers += [string]($index + 1)
            }
        }
    }

    $promptSuffix = if (@($defaultNumbers).Count -gt 0) {
        "Choose numbers separated by commas (e.g. 1,2) [{0}]" -f ($defaultNumbers -join ",")
    }
    else {
        "Choose numbers separated by commas (e.g. 1,2)"
    }

    while ($true) {
        Write-Host ""
        Write-Host $Prompt -ForegroundColor Yellow

        for ($index = 0; $index -lt $Options.Count; $index++) {
            $option = $Options[$index]
            Write-Host ("{0}. {1}" -f ($index + 1), $option.Label)
        }

        $raw = Read-Host $promptSuffix

        if ([string]::IsNullOrWhiteSpace($raw) -and @($defaultNumbers).Count -gt 0) {
            $raw = $defaultNumbers -join ","
        }

        $keys = @()
        $valid = $true

        foreach ($part in ($raw -split ',')) {
            $part = $part.Trim()
            if ($part -match '^\d+$') {
                $numericIndex = [int]$part - 1
                if ($numericIndex -ge 0 -and $numericIndex -lt $Options.Count) {
                    $key = $Options[$numericIndex].Key
                    if ($keys -notcontains $key) {
                        $keys += $key
                    }
                }
                else {
                    $valid = $false
                }
            }
            elseif (-not [string]::IsNullOrWhiteSpace($part)) {
                $valid = $false
            }
        }

        if ($valid -and @($keys).Count -gt 0) {
            return $keys
        }

        Write-Host "Invalid choice. Try again." -ForegroundColor Red
    }
}

function Read-YesNo {
    param(
        [string]$Prompt,
        [bool]$Default = $true
    )

    $defaultToken = if ($Default) { "Y/n" } else { "y/N" }

    while ($true) {
        $raw = Read-Host ("{0} [{1}]" -f $Prompt, $defaultToken)

        if ([string]::IsNullOrWhiteSpace($raw)) {
            return $Default
        }

        switch ($raw.Trim().ToLowerInvariant()) {
            "y" { return $true }
            "yes" { return $true }
            "n" { return $false }
            "no" { return $false }
            default { Write-Host "Please answer yes or no." -ForegroundColor Red }
        }
    }
}

function Ensure-ParentDirectory {
    param([string]$Path)

    $parent = Split-Path -Path $Path -Parent
    if (-not [string]::IsNullOrWhiteSpace($parent) -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
}

function Get-SourceCommit {
    param([string]$SourceRoot)

    if (-not (Test-Path -LiteralPath (Join-Path $SourceRoot ".git"))) {
        return ""
    }

    $prevPref = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $sha = (& git -C $SourceRoot rev-parse HEAD 2>$null)
        if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace([string]$sha)) {
            return ([string]$sha).Trim()
        }
    }
    catch {
    }
    finally {
        $ErrorActionPreference = $prevPref
    }

    return ""
}

function Compare-FilesEqual {
    param(
        [string]$SourceFile,
        [string]$DestinationFile
    )

    $srcItem = Get-Item -LiteralPath $SourceFile -Force
    $dstItem = Get-Item -LiteralPath $DestinationFile -Force

    if ($srcItem.Length -ne $dstItem.Length) {
        return $false
    }

    $srcHash = (Get-FileHash -LiteralPath $SourceFile -Algorithm SHA256).Hash
    $dstHash = (Get-FileHash -LiteralPath $DestinationFile -Algorithm SHA256).Hash
    return ($srcHash -eq $dstHash)
}

function Expand-SelectionFiles {
    param(
        [string]$SourceRoot,
        [string]$RelativePath
    )

    $sourcePath = Join-Path $SourceRoot $RelativePath
    if (-not (Test-Path -LiteralPath $sourcePath)) {
        throw "Missing source path: $RelativePath"
    }

    $item = Get-Item -LiteralPath $sourcePath -Force
    $files = @()

    if ($item -is [System.IO.DirectoryInfo]) {
        $fullRoot = [System.IO.Path]::GetFullPath($SourceRoot).TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
        $children = @(Get-ChildItem -LiteralPath $sourcePath -File -Recurse -Force | Sort-Object FullName)
        foreach ($child in $children) {
            $fullChild = [System.IO.Path]::GetFullPath($child.FullName)
            $rel = $fullChild.Substring($fullRoot.Length).Replace('\', '/')
            $files += $rel
        }
    }
    else {
        $files += $RelativePath.Replace('\', '/')
    }

    return $files
}

function Sync-File {
    param(
        [string]$SourceRoot,
        [string]$DestinationRoot,
        [string]$RelativePath,
        [bool]$OverwriteExisting,
        [System.Collections.Generic.List[string]]$Added,
        [System.Collections.Generic.List[string]]$Updated,
        [System.Collections.Generic.List[string]]$Unchanged,
        [System.Collections.Generic.List[string]]$Skipped
    )

    $sourceFile = Join-Path $SourceRoot $RelativePath
    $destinationFile = Join-Path $DestinationRoot $RelativePath

    if (-not (Test-Path -LiteralPath $sourceFile -PathType Leaf)) {
        throw "Missing source file: $RelativePath"
    }

    if (-not (Test-Path -LiteralPath $destinationFile)) {
        Ensure-ParentDirectory -Path $destinationFile
        Copy-Item -LiteralPath $sourceFile -Destination $destinationFile -Force
        $Added.Add($RelativePath)
        return
    }

    if (Test-Path -LiteralPath $destinationFile -PathType Container) {
        throw "Destination path is a directory, expected a file: $RelativePath"
    }

    if (Compare-FilesEqual -SourceFile $sourceFile -DestinationFile $destinationFile) {
        $Unchanged.Add($RelativePath)
        return
    }

    if ($OverwriteExisting) {
        Copy-Item -LiteralPath $sourceFile -Destination $destinationFile -Force
        $Updated.Add($RelativePath)
    }
    else {
        $Skipped.Add($RelativePath)
    }
}

function Add-UniquePath {
    param(
        [System.Collections.Generic.List[string]]$Paths,
        [string]$RelativePath
    )

    $normalized = $RelativePath.Replace('\', '/')
    if (-not $Paths.Contains($normalized)) {
        $Paths.Add($normalized)
    }
}

$resolvedTarget = (Resolve-Path -LiteralPath $TargetPath).ProviderPath

Write-Section "Architecture Guidelines Kit Installer"
Write-Host "Target repo: $resolvedTarget"

$savedConfig = Read-KitConfig -TargetRoot $resolvedTarget
$sourceRepoExplicit = $PSBoundParameters.ContainsKey("SourceRepo")
$branchExplicit = $PSBoundParameters.ContainsKey("Branch")
$overwriteExplicit = $PSBoundParameters.ContainsKey("Overwrite") -or $PSBoundParameters.ContainsKey("NoOverwrite")

$isUpdateRun = $false
$useSavedSelections = $false
$defaults = $null
$installMode = "existing"
$projectType = "generic"
$frontendFrameworks = @()
$backendFrameworks = @()
$setupLevel = "minimal"
$includeAgents = $false
$includeWorkflow = $false
$includeSpecs = $true
$includeMobile = $false
$includeAdrStarters = $false
$overwriteExisting = $false

if ($null -ne $savedConfig) {
    Show-KitConfigSummary -Config $savedConfig

    if ($Update.IsPresent) {
        $action = "use_saved"
    }
    else {
        $action = Read-Choice -Prompt "What would you like to do?" -DefaultKey "use_saved" -Options @(
            @{ Key = "use_saved"; Label = "Update guidelines using saved settings" },
            @{ Key = "reconfigure"; Label = "Change settings and update guidelines" },
            @{ Key = "fresh"; Label = "Fresh install (ignore saved settings)" }
        )
    }

    if ($action -eq "use_saved") {
        $isUpdateRun = $true
        $useSavedSelections = $true
        $installMode = $savedConfig.InstallMode
        $projectType = $savedConfig.ProjectType
        $frontendFrameworks = @($savedConfig.FrontendFrameworks)
        $backendFrameworks = @($savedConfig.BackendFrameworks)
        $setupLevel = $savedConfig.SetupLevel
        $includeAgents = [bool]$savedConfig.IncludeAgents
        $includeWorkflow = [bool]$savedConfig.IncludeWorkflow
        $includeSpecs = [bool]$savedConfig.IncludeSpecs
        $includeMobile = [bool]$savedConfig.IncludeMobile
        $includeAdrStarters = [bool]$savedConfig.IncludeAdrStarters
    }
    elseif ($action -eq "reconfigure") {
        $isUpdateRun = $true
        $defaults = $savedConfig
        $installMode = $savedConfig.InstallMode
    }

    if ($action -ne "fresh") {
        if (-not $sourceRepoExplicit -and -not [string]::IsNullOrWhiteSpace($savedConfig.SourceRepo)) {
            $SourceRepo = $savedConfig.SourceRepo
        }
        if (-not $branchExplicit -and -not [string]::IsNullOrWhiteSpace($savedConfig.Branch)) {
            $Branch = $savedConfig.Branch
        }
    }
}
else {
    $hasExistingGuidelines = Test-Path -LiteralPath (Join-Path $resolvedTarget "CONSTITUTION.md")

    if ($Update.IsPresent) {
        $setupAction = "update"
    }
    else {
        $defaultSetupAction = if ($hasExistingGuidelines) { "update" } else { "new" }
        $setupAction = Read-Choice -Prompt "What are you setting up?" -DefaultKey $defaultSetupAction -Options @(
            @{ Key = "new"; Label = "New project repo" },
            @{ Key = "existing"; Label = "Existing project repo (first-time adoption)" },
            @{ Key = "update"; Label = "Update existing guidelines in this repo" }
        )
    }

    if ($setupAction -eq "update") {
        $isUpdateRun = $true
        Write-Host ""
        Write-Host ("No {0} found yet. Answer the setup questions once and your choices will be saved for future updates." -f $ConfigFileName) -ForegroundColor Cyan

        $hasBootstrapDoc = Test-Path -LiteralPath (Join-Path $resolvedTarget "NEW_PROJECT_BOOTSTRAP.md")
        $hasAdoptionDoc = Test-Path -LiteralPath (Join-Path $resolvedTarget "EXISTING_PROJECT_ADOPTION.md")
        $installMode = if ($hasBootstrapDoc -and -not $hasAdoptionDoc) { "new" } else { "existing" }
    }
    else {
        $installMode = $setupAction
    }
}

if (-not $useSavedSelections) {
    if ($null -eq $defaults -and -not $isUpdateRun -and $null -ne $savedConfig) {
        $installMode = Read-Choice -Prompt "What are you setting up?" -DefaultKey "new" -Options @(
            @{ Key = "new"; Label = "New project repo" },
            @{ Key = "existing"; Label = "Existing project repo" }
        )
    }

    $defaultProjectType = if ($null -ne $defaults) { $defaults.ProjectType } else { "mobile" }
    $projectType = Read-Choice -Prompt "What kind of project is this?" -DefaultKey $defaultProjectType -Options @(
        @{ Key = "frontend"; Label = "Frontend only" },
        @{ Key = "backend"; Label = "Backend only" },
        @{ Key = "mobile"; Label = "Mobile only (React Native/Expo)" },
        @{ Key = "fullstack"; Label = "Full stack" },
        @{ Key = "generic"; Label = "Generic or undecided" }
    )

    $frontendFrameworks = @()
    $backendFrameworks = @()

    if ($projectType -eq "frontend" -or $projectType -eq "fullstack") {
        $defaultFrontend = if ($null -ne $defaults) { @($defaults.FrontendFrameworks) } else { @() }
        $frontendFrameworks = @(Read-MultiChoice -Prompt "Which frontend framework(s)?" -DefaultKeys $defaultFrontend -Options @(
            @{ Key = "nextjs"; Label = "Next.js" },
            @{ Key = "angular"; Label = "Angular (standalone)" }
        ))
    }

    if ($projectType -eq "backend" -or $projectType -eq "fullstack") {
        $defaultBackend = if ($null -ne $defaults) { @($defaults.BackendFrameworks) } else { @() }
        $backendFrameworks = @(Read-MultiChoice -Prompt "Which backend framework(s)?" -DefaultKeys $defaultBackend -Options @(
            @{ Key = "fastapi"; Label = "FastAPI" },
            @{ Key = "django"; Label = "Django + DRF" },
            @{ Key = "express"; Label = "Express + TypeScript" }
        ))
    }

    $defaultSetupLevel = if ($null -ne $defaults) { $defaults.SetupLevel } else { "minimal" }
    $setupLevel = Read-Choice -Prompt "How much guidance do you want?" -DefaultKey $defaultSetupLevel -Options @(
        @{ Key = "minimal"; Label = "Minimal core guidance" },
        @{ Key = "full"; Label = "Full governance setup" }
    )

    $defaultAgents = if ($null -ne $defaults) { [bool]$defaults.IncludeAgents } else { $setupLevel -eq "full" }
    $defaultWorkflow = if ($null -ne $defaults) { [bool]$defaults.IncludeWorkflow } else { $setupLevel -eq "full" }
    $defaultSpecs = if ($null -ne $defaults) { [bool]$defaults.IncludeSpecs } else { $true }
    $defaultMobile = if ($null -ne $defaults) { [bool]$defaults.IncludeMobile } else { $projectType -eq "mobile" }
    $defaultAdr = if ($null -ne $defaults) { [bool]$defaults.IncludeAdrStarters } else { $setupLevel -eq "full" }

    $includeAgents = Read-YesNo -Prompt "Include custom agents (Copilot, opencode, and Antigravity)?" -Default $defaultAgents
    $includeWorkflow = Read-YesNo -Prompt "Include workflow guides?" -Default $defaultWorkflow
    $includeSpecs = Read-YesNo -Prompt "Include spec templates and spec guides?" -Default $defaultSpecs
    $includeMobile = Read-YesNo -Prompt "Also include mobile (React Native/Expo) guidance?" -Default $defaultMobile
    $includeAdrStarters = Read-YesNo -Prompt "Include starter ADR files?" -Default $defaultAdr
}

if ($overwriteExplicit) {
    if ($NoOverwrite.IsPresent) {
        $overwriteExisting = $false
    }
    else {
        $overwriteExisting = $Overwrite.IsPresent
    }
}
elseif ($Update.IsPresent -and $useSavedSelections) {
    $overwriteExisting = $true
}
else {
    $overwriteExisting = Read-YesNo -Prompt "Overwrite existing files that differ from upstream?" -Default $isUpdateRun
}

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("architecture-guidelines-kit-" + [guid]::NewGuid().ToString("N"))
$clonedSourceRoot = Join-Path $tempRoot "source"

$repoCloneUrl = "https://github.com/{0}.git" -f $SourceRepo

$added = [System.Collections.Generic.List[string]]::new()
$updated = [System.Collections.Generic.List[string]]::new()
$unchanged = [System.Collections.Generic.List[string]]::new()
$skipped = [System.Collections.Generic.List[string]]::new()
$pathsToCopy = [System.Collections.Generic.List[string]]::new()
$filesToSync = [System.Collections.Generic.List[string]]::new()

try {
    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot) -and (Test-InstallerSourceRoot -Path $PSScriptRoot)) {
        $sourceRoot = $PSScriptRoot
        Write-Section "Using local source repo"
        Write-Host $sourceRoot
    }
    else {
        New-Item -ItemType Directory -Path $tempRoot | Out-Null

        Write-Section "Cloning source repo"
        Write-Host ("{0} (branch: {1})" -f $repoCloneUrl, $Branch)

        $prevPref = $ErrorActionPreference
        try {
            $ErrorActionPreference = "Continue"
            & git clone --depth 1 --branch $Branch $repoCloneUrl $clonedSourceRoot | Out-Null
            $cloneExitCode = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $prevPref
        }

        if ($cloneExitCode -ne 0 -or -not (Test-InstallerSourceRoot -Path $clonedSourceRoot)) {
            throw "Failed to clone a usable source repo from $repoCloneUrl (branch: $Branch)"
        }

        $sourceRoot = $clonedSourceRoot
    }

    $sourceCommit = Get-SourceCommit -SourceRoot $sourceRoot

    if ($isUpdateRun -and $null -ne $savedConfig -and -not [string]::IsNullOrWhiteSpace($sourceCommit)) {
        $newShort = $sourceCommit.Substring(0, [Math]::Min(7, $sourceCommit.Length))
        if (-not [string]::IsNullOrWhiteSpace($savedConfig.SourceCommit)) {
            $oldShort = $savedConfig.SourceCommit.Substring(0, [Math]::Min(7, $savedConfig.SourceCommit.Length))
            if ($savedConfig.SourceCommit -eq $sourceCommit) {
                Write-Host ("Upstream commit: {0} (same commit as last sync; verifying files)" -f $newShort) -ForegroundColor Gray
            }
            else {
                Write-Host ("Updating guidelines: {0} -> {1}" -f $oldShort, $newShort) -ForegroundColor Cyan
            }
        }
        else {
            Write-Host ("Upstream commit: {0}" -f $newShort) -ForegroundColor Cyan
        }
    }

    Add-UniquePath -Paths $pathsToCopy -RelativePath "CONSTITUTION.md"
    Add-UniquePath -Paths $pathsToCopy -RelativePath "AGENTS.md"
    Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/architecture"
    Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/shared"
    Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/adr/README.md"
    Add-UniquePath -Paths $pathsToCopy -RelativePath "scripts/validate-specs.sh"
    Add-UniquePath -Paths $pathsToCopy -RelativePath "scripts/sync-agents.sh"
    Add-UniquePath -Paths $pathsToCopy -RelativePath "templates/linters"

    if ($installMode -eq "new") {
        Add-UniquePath -Paths $pathsToCopy -RelativePath "NEW_PROJECT_BOOTSTRAP.md"
    }
    else {
        Add-UniquePath -Paths $pathsToCopy -RelativePath "EXISTING_PROJECT_ADOPTION.md"
    }

    foreach ($framework in @($frontendFrameworks)) {
        switch ($framework) {
            "nextjs" {
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/frontend/FRONTEND_GUIDELINE.md"
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/frontend/naming.md"
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/frontend/testing.md"
            }
            "angular" {
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/frontend/ANGULAR_GUIDELINE.md"
            }
        }
    }

    foreach ($framework in @($backendFrameworks)) {
        switch ($framework) {
            "fastapi" {
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/backend/BACKEND_GUIDELINE.md"
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/backend/api-design.md"
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/backend/database.md"
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/backend/migrations.md"
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/backend/naming.md"
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/backend/security.md"
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/backend/testing.md"
            }
            "django" {
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/backend/DJANGO_GUIDELINE.md"
            }
            "express" {
                Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/backend/EXPRESS_GUIDELINE.md"
            }
        }
    }

    if ($includeMobile) {
        Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/mobile"
    }

    if ($includeWorkflow) {
        Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/workflow"
    }

    if ($includeSpecs) {
        Add-UniquePath -Paths $pathsToCopy -RelativePath "specs"
    }

    if ($includeAdrStarters) {
        Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/adr/0003-use-server-managed-sessions.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/adr/0004-reject-client-tampering-of-protected-fields.md"

        foreach ($framework in @($frontendFrameworks)) {
            switch ($framework) {
                "nextjs" {
                    Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/adr/0001-adopt-feature-driven-frontend.md"
                }
                "angular" {
                    Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/adr/0006-adopt-angular-standalone-frontend.md"
                }
            }
        }

        foreach ($framework in @($backendFrameworks)) {
            switch ($framework) {
                "fastapi" {
                    Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/adr/0002-adopt-layered-fastapi-backend.md"
                }
                "django" {
                    Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/adr/0007-adopt-django-drf-backend.md"
                }
                "express" {
                    Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/adr/0008-adopt-express-typescript-backend.md"
                }
            }
        }

        if ($includeMobile) {
            Add-UniquePath -Paths $pathsToCopy -RelativePath "docs/adr/0005-adopt-react-native-expo-for-mobile.md"
        }
    }

    if ($includeAgents) {
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/README.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/prompts"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/architect.agent.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/reviewer.agent.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/tester.agent.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/refactor.agent.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/documentation.agent.md"

        Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/README.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/opencode.json"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/commands"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/architect.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/reviewer.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/tester.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/refactor.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/documentation.md"

        # Antigravity (.agents/): rules + core SDD/role skills, physical files only.
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/README.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/rules/constitution.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/spec-propose/SKILL.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/spec-plan/SKILL.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/spec-tasks/SKILL.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/spec-verify/SKILL.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/system-architect/SKILL.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/code-reviewer/SKILL.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/test-runner/SKILL.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/refactor-guide/SKILL.md"
        Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/doc-writer/SKILL.md"

        foreach ($framework in @($frontendFrameworks)) {
            switch ($framework) {
                "nextjs" {
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/expert-nextjs-developer.agent.md"
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/nextjs-architect.md"
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/nextjs-architect/SKILL.md"
                }
                "angular" {
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/expert-angular-developer.agent.md"
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/angular-architect.md"
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/angular-architect/SKILL.md"
                }
            }
        }
        if (@($frontendFrameworks).Count -gt 0) {
            Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/instructions/FRONTEND_INSTRUCTIONS.md"
            Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/rules/frontend-rules.md"
        }

        foreach ($framework in @($backendFrameworks)) {
            switch ($framework) {
                "fastapi" {
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/expert-fastapi-developer.agent.md"
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/fastapi-architect.md"
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/fastapi-architect/SKILL.md"
                }
                "django" {
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/expert-django-developer.agent.md"
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/django-architect.md"
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/django-architect/SKILL.md"
                }
                "express" {
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/expert-express-developer.agent.md"
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/express-architect.md"
                    Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/express-architect/SKILL.md"
                }
            }
        }
        if (@($backendFrameworks).Count -gt 0) {
            Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/instructions/BACKEND_INSTRUCTIONS.md"
            Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/rules/backend-rules.md"
        }

        if ($includeMobile) {
            Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/agents/expert-react-native-developer.agent.md"
            Add-UniquePath -Paths $pathsToCopy -RelativePath ".opencode/agents/react-native-architect.md"
            Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/skills/react-native-architect/SKILL.md"
            Add-UniquePath -Paths $pathsToCopy -RelativePath ".github/instructions/MOBILE_INSTRUCTIONS.md"
            Add-UniquePath -Paths $pathsToCopy -RelativePath ".agents/rules/mobile-rules.md"
        }
    }

    foreach ($relativePath in $pathsToCopy) {
        $expanded = @(Expand-SelectionFiles -SourceRoot $sourceRoot -RelativePath $relativePath)
        foreach ($filePath in $expanded) {
            Add-UniquePath -Paths $filesToSync -RelativePath $filePath
        }
    }

    Write-Section $(if ($isUpdateRun) { "Syncing selected files" } else { "Copying selected files" })
    foreach ($filePath in $filesToSync) {
        Sync-File `
            -SourceRoot $sourceRoot `
            -DestinationRoot $resolvedTarget `
            -RelativePath $filePath `
            -OverwriteExisting:$overwriteExisting `
            -Added $added `
            -Updated $updated `
            -Unchanged $unchanged `
            -Skipped $skipped
    }

    Write-KitConfig -TargetRoot $resolvedTarget -Config @{
        SourceRepo         = $SourceRepo
        Branch             = $Branch
        SourceCommit       = $sourceCommit
        InstallMode        = $installMode
        ProjectType        = $projectType
        FrontendFrameworks = @($frontendFrameworks)
        BackendFrameworks  = @($backendFrameworks)
        SetupLevel         = $setupLevel
        IncludeAgents      = $includeAgents
        IncludeWorkflow    = $includeWorkflow
        IncludeSpecs       = $includeSpecs
        IncludeMobile      = $includeMobile
        IncludeAdrStarters = $includeAdrStarters
    }

    Write-Section $(if ($isUpdateRun) { "Update summary" } else { "Install summary" })
    Write-Host ("Added (new): {0}" -f $added.Count) -ForegroundColor Green
    foreach ($entry in $added) {
        Write-Host ("  + {0}" -f $entry)
    }

    if ($updated.Count -gt 0 -or $isUpdateRun) {
        Write-Host ("Updated: {0}" -f $updated.Count) -ForegroundColor Cyan
        foreach ($entry in $updated) {
            Write-Host ("  ~ {0}" -f $entry)
        }
    }

    if ($unchanged.Count -gt 0) {
        Write-Host ("Unchanged (already up to date): {0}" -f $unchanged.Count) -ForegroundColor Gray
    }

    if ($skipped.Count -gt 0) {
        Write-Host ("Skipped (existing differs): {0}" -f $skipped.Count) -ForegroundColor DarkYellow
        foreach ($entry in $skipped) {
            Write-Host ("  ! {0}" -f $entry)
        }
        Write-Host "Tip: Re-run and choose overwrite ('y') to pull upstream updates for skipped files." -ForegroundColor DarkYellow
    }

    Write-Host ""
    Write-Host ("Saved selection manifest to {0} for 1-step future updates." -f $ConfigFileName) -ForegroundColor Cyan

    if ($updated.Count -gt 0) {
        Write-Host "Run 'git diff' to review updated guideline files and restore any project-specific customizations." -ForegroundColor Yellow
    }

    if (-not $isUpdateRun) {
        Write-Section "Read these first"
        Write-Host "1. CONSTITUTION.md"
        Write-Host "2. docs/architecture/ARCHITECTURE_GUIDELINE.md"
        Write-Host "3. docs/shared/"
        if (@($frontendFrameworks).Count -gt 0) {
            Write-Host "4. the copied frontend framework doc(s) in docs/frontend/"
        }
        if (@($backendFrameworks).Count -gt 0) {
            Write-Host "4. the copied backend framework doc(s) in docs/backend/"
        }
        if ($includeMobile) {
            Write-Host "4. docs/mobile/"
        }

        Write-Host ""
        Write-Host "Trim or rewrite anything that does not match the target repo before real feature work starts." -ForegroundColor Cyan
    }
}
finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
