# Regression test for the installation manifest and game build provenance.
# Run on Windows:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\test_installation_manifest.ps1
$ErrorActionPreference = "Stop"

$helper = Join-Path $PSScriptRoot "..\tools\diagnostics-helper\Upload-Diagnostics.ps1"
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($helper, [ref]$tokens, [ref]$errors)
if ($errors -and $errors.Count -gt 0) { throw "Helper parse failed: $($errors[0].Message)" }

function Assert-Test($condition, $message) {
    if (-not $condition) { throw "ASSERT FAILED: $message" }
}

$wanted = @("Find-InstallationManifest", "Read-InstallationManifest", "Get-VersionCore", "Get-ObservedBuilds", "Get-InstallationEvidence",
    "Get-SegmentChain", "Format-ProvenanceSummary", "Process-DiagnosticSession", "ConvertTo-SortedValue", "New-EventChunks", "WriteExactText",
    "Write-LocalExport", "Sha256Hex", "GitBlobId", "Test-VerifiedDirectory", "Confirm-RemoteFile", "Get-SessionKey", "Complete-VerifiedSession")
foreach ($fn in $ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
    if ($wanted -contains $fn.Name) { . ([scriptblock]::Create($fn.Extent.Text)) }
}

$testRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$work = Join-Path $testRoot ("sui-installation-" + [guid]::NewGuid().ToString("N"))
function New-Install($name, $manifestText) {
    $root = Join-Path $work $name
    $saved = Join-Path $root (Join-Path "WTF" (Join-Path "Account" (Join-Path "ACCOUNT NAME" "SavedVariables")))
    New-Item -ItemType Directory -Force -Path $saved | Out-Null
    $sv = Join-Path $saved "SurvivorUI.lua"
    Set-Content -LiteralPath $sv -Value "SurvivorUIRebornDiagnostics = {}" -Encoding UTF8
    if ($null -ne $manifestText) {
        $azs = Join-Path $root ".azs"
        New-Item -ItemType Directory -Force -Path $azs | Out-Null
        Set-Content -LiteralPath (Join-Path $azs "installed.json") -Value $manifestText -Encoding UTF8
    }
    return @{ Root = $root; SavedVariables = $sv; Manifest = (Join-Path (Join-Path $root ".azs") "installed.json") }
}
function Set-ModifiedAt($path, $unixSeconds) {
    (Get-Item -LiteralPath $path).LastWriteTimeUtc = [DateTimeOffset]::FromUnixTimeSeconds($unixSeconds).UtcDateTime
}

try {
    $good = New-Install "Azeroth Survivors" '{"version":"0.8.3","serial":1795892367,"launch":"AzerothSurvivorsGame.exe","files":[]}'
    $found = Find-InstallationManifest $good.SavedVariables
    Assert-Test ($found -eq $good.Manifest) "the manifest is found from SavedVariables in a path with spaces"
    Set-ModifiedAt $found 1795900000
    $install = Read-InstallationManifest $found
    Assert-Test ($install.status -eq "read" -and $install.version -eq "0.8.3" -and $install.serial -eq 1795892367) "version and serial are read"
    Assert-Test ($install.modifiedAt -eq 1795900000) "the manifest time is read in UTC seconds"

    $missing = New-Install "No Manifest" $null
    Assert-Test ($null -eq (Find-InstallationManifest $missing.SavedVariables)) "a missing manifest is not invented"
    $outer = New-Install "Outer" '{"version":"9.9.9","serial":1}'
    $nested = Join-Path $outer.Root "Games/Azeroth Survivors/WTF/Account/ACCOUNT NAME/SavedVariables/SurvivorUI.lua"
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $nested) | Out-Null
    Set-Content -LiteralPath $nested -Value "SurvivorUIRebornDiagnostics = {}" -Encoding UTF8
    Assert-Test ($null -eq (Find-InstallationManifest $nested)) "a manifest above the game root is never taken"
    Assert-Test ($null -eq (Find-InstallationManifest (Join-Path $work "loose/SurvivorUI.lua"))) "a path without WTF has no game root"
    Assert-Test ((Read-InstallationManifest $null).status -eq "missing") "a missing manifest reports missing"
    Assert-Test ($null -eq (Find-InstallationManifest $null)) "an unknown SavedVariables path finds nothing"

    $broken = New-Install "Broken" '{"version":"0.8.3","serial":'
    Assert-Test ((Read-InstallationManifest (Find-InstallationManifest $broken.SavedVariables)).status -eq "unreadable") "malformed JSON is unreadable"
    $partial = New-Install "Partial" '{"version":"0.8.3"}'
    Assert-Test ((Read-InstallationManifest (Find-InstallationManifest $partial.SavedVariables)).status -eq "malformed") "a manifest without a serial is malformed"
    $wrongType = New-Install "Wrong Type" '{"version":8,"serial":"x"}'
    Assert-Test ((Read-InstallationManifest (Find-InstallationManifest $wrongType.SavedVariables)).status -eq "malformed") "wrong field types are malformed"

    Assert-Test ((Get-VersionCore "v0.8.3") -eq "0.8.3" -and (Get-VersionCore "0.8.3-hotfix") -eq "0.8.3") "handshake builds are compared by version"
    Assert-Test ($null -eq (Get-VersionCore "?")) "the native unknown build has no version"

    $same = Get-InstallationEvidence @{ gameBuild = "0.8.3"; startedAt = 1795915939 } $install
    Assert-Test ($same.association -eq "same_installation" -and $same.serial -eq 1795892367) "an installation unchanged since the start is the session's"
    Assert-Test ($same.provenance -eq "upload_time_manifest") "the installation keeps its provenance"
    Assert-Test ($same.associationBasis -eq "runtime_handshake+manifest_mtime") "same_installation names its handshake and modification-time basis"
    $historical = Get-InstallationEvidence @{ startedAt = 1795100000 } $install
    Assert-Test ($historical.association -eq "unverified" -and $historical.associationBasis -eq "none") "a session older than the installation gets no serial association"
    $mtimeOnly = Get-InstallationEvidence @{ startedAt = 1795915939 } $install
    Assert-Test ($mtimeOnly.association -eq "same_installation" -and $mtimeOnly.associationBasis -eq "manifest_mtime") "without a handshake the association is labelled as inferred from the modification time"
    $mismatch = Get-InstallationEvidence @{ gameBuild = "0.8.2"; startedAt = 1795915939 } $install
    Assert-Test ($mismatch.association -eq "different_build" -and $mismatch.associationBasis -eq "runtime_handshake") "a different handshake build is never associated"
    $updated = Get-InstallationEvidence @{ gameBuild = "v0.8.3"; startedAt = 1795800000 } $install
    Assert-Test ($updated.association -eq "version_match") "a later reinstall of the same version leaves the serial unattributed"
    $unknown = Get-InstallationEvidence @{ startedAt = 1795915939 } @{ status = "missing" }
    Assert-Test ($unknown.status -eq "missing" -and -not $unknown.Contains("serial")) "a missing manifest exports no serial"
    Assert-Test ($null -eq (Get-InstallationEvidence @{} $null)) "no manifest lookup adds no field"

    $ScriptDir = Join-Path $work "helper"
    $BaseDir = "test"
    $Repo = "example/private-fixture"
    $script:VerifiedIndex = @{}
    $script:remoteFiles = @{}
    $script:remoteReads = 0
    $script:remoteWrites = 0
    function GetRemoteText($path) { $script:remoteReads++; return $script:remoteFiles[$path] }
    function PutFile($path, $content, $message) { $script:remoteWrites++; $script:remoteFiles[$path] = $content }
    function GhApi($method, $path) {
        $script:remoteReads++
        $base = $path.Substring(("repos/$Repo/contents/").Length)
        foreach ($file in $script:remoteFiles.Keys) {
            if ($file.StartsWith("$base/")) {
                [pscustomobject]@{ type = "file"; name = ($file.Substring($base.Length + 1)); sha = (GitBlobId $script:remoteFiles[$file]) }
            }
        }
    }
    $events = @(@{ seq = 1; type = "session_start"; data = @{} })
    $db = @{ sessions = @{
        "build-fixture" = @{ status = "completed"; startedAt = 1795915939; gameBuild = "0.8.3"; gameProto = 1; interfaceProto = 1; events = $events }
        "historical-fixture" = @{ status = "completed"; startedAt = 1795100000; events = $events }
    } }
    $script:Installation = $install
    $null = Process-DiagnosticSession "build-fixture" $false
    $metadata = $script:remoteFiles["test/build-fixture/metadata.json"] | ConvertFrom-Json
    Assert-Test ($metadata.gameBuild -eq "0.8.3" -and $metadata.gameProto -eq 1 -and $metadata.interfaceProto -eq 1) "the handshake build is exported"
    Assert-Test ($metadata.installation.association -eq "same_installation" -and $metadata.installation.serial -eq 1795892367) "the matching installation is exported with its serial"
    $summary = $script:remoteFiles["test/build-fixture/summary.md"]
    Assert-Test ($summary -like "*Game build (runtime-reported, server handshake): 0.8.3*" -and $summary -like "*Installation manifest at upload: 0.8.3, serial 1795892367*") "the summary shows both provenances"
    Assert-Test ($summary -like "*Installation association: same_installation (runtime-reported version matches; unchanged installation inferred from the manifest modification time)*") "the summary names the association's confidence"
    $null = Process-DiagnosticSession "historical-fixture" $false
    $old = $script:remoteFiles["test/historical-fixture/metadata.json"] | ConvertFrom-Json
    Assert-Test (-not $old.PSObject.Properties["gameBuild"] -and $old.installation.association -eq "unverified") "a historical session is not attributed to the current installation"

    $uploaded = $script:remoteFiles["test/build-fixture/metadata.json"]
    $script:remoteReads = 0
    $script:remoteWrites = 0
    $script:Installation = [ordered]@{ status = "read"; version = "0.8.4"; serial = 1796000000; modifiedAt = 1796000000 }
    $result = Process-DiagnosticSession "build-fixture" $false
    Assert-Test ($result.Status -eq "verified" -and $script:remoteReads -eq 1 -and $script:remoteWrites -eq 0) "a game update keeps a verified session on the one-listing path"
    $script:VerifiedIndex = @{}
    $result = Process-DiagnosticSession "build-fixture" $false
    Assert-Test ($result.Status -eq "verified" -and $script:remoteWrites -eq 0) "without the index an update still verifies by events and uploads nothing"
    Assert-Test ($script:remoteFiles["test/build-fixture/metadata.json"] -eq $uploaded) "the uploaded metadata is never rewritten"
    $old = $script:remoteFiles["test/historical-fixture/metadata.json"] | ConvertFrom-Json
    Assert-Test ($old.installation.association -eq "unverified" -and $old.installation.version -eq "0.8.3") "the historical session keeps the attribution it was uploaded with"
    $script:VerifiedIndex = @{}
    $script:remoteFiles["test/build-fixture/events-001.json"] = "damaged"
    $result = Process-DiagnosticSession "build-fixture" $false
    $repaired = $script:remoteFiles["test/build-fixture/metadata.json"] | ConvertFrom-Json
    Assert-Test ($result.Status -eq "recovered") "a damaged remote copy is repaired"
    Assert-Test ($script:remoteFiles["test/build-fixture/metadata.json"] -eq $uploaded -and $repaired.installation.association -eq "same_installation") "a repair keeps the original attribution"
    $manifest = $script:remoteFiles["test/build-fixture/manifest.json"] | ConvertFrom-Json
    foreach ($name in $manifest.files.PSObject.Properties.Name) {
        Assert-Test ((Sha256Hex $script:remoteFiles["test/build-fixture/$name"]) -eq $manifest.files.$name) "the repaired manifest matches $name"
    }
    Write-Host "PASS: installation manifest and game build provenance"
} finally {
    if (Test-Path -LiteralPath $work) {
        $resolved = (Resolve-Path -LiteralPath $work).ProviderPath
        if ([IO.Path]::GetDirectoryName($resolved) -eq $testRoot.TrimEnd('\', '/')) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
