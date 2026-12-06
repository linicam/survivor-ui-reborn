# Regression test for diagnostic provenance edge cases and segment chains:
# multiple observed builds, lost original metadata during a repair, local
# exports after a game update, segment gaps, interrupted uploads and retained
# uploaded sessions. No network access.
# Run on Windows:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\test_diagnostic_provenance.ps1
$ErrorActionPreference = "Stop"

$helper = Join-Path $PSScriptRoot "..\tools\diagnostics-helper\Upload-Diagnostics.ps1"
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($helper, [ref]$tokens, [ref]$errors)
if ($errors -and $errors.Count -gt 0) { throw "Helper parse failed: $($errors[0].Message)" }

$wanted = @("Get-VersionCore", "Get-ObservedBuilds", "Get-InstallationEvidence", "Get-SegmentChain", "Format-ProvenanceSummary",
    "Process-DiagnosticSession", "ConvertTo-SortedValue", "New-EventChunks", "WriteExactText", "Write-LocalExport",
    "Sha256Hex", "GitBlobId", "Test-VerifiedDirectory", "Confirm-RemoteFile", "Get-SessionKey", "Complete-VerifiedSession")
foreach ($fn in $ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
    if ($wanted -contains $fn.Name) { . ([scriptblock]::Create($fn.Extent.Text)) }
}

function Assert-Test($condition, $message) {
    if (-not $condition) { throw "ASSERT FAILED: $message" }
}
$script:failures = 0
function Test-Case($name, [scriptblock]$body) {
    try { & $body; Write-Host "PASS $name" }
    catch { $script:failures++; Write-Host "FAIL $name -- $($_.Exception.Message)" }
}

$testRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$ScriptDir = Join-Path $testRoot ("sui-provenance-" + [guid]::NewGuid().ToString("N"))
$BaseDir = "test"
$Repo = "example/private-fixture"
function Reset-Remote {
    $script:VerifiedIndex = @{}
    $script:remoteFiles = @{}
    $script:remoteReads = 0
    $script:remoteWrites = 0
}
function GetRemoteText($path) { $script:remoteReads++; return $script:remoteFiles[$path] }
# Like the helper's PutFile, identical content creates no commit.
function PutFile($path, $content, $message) {
    if ($script:remoteFiles[$path] -ceq $content) { return }
    $script:remoteWrites++; $script:remoteFiles[$path] = $content
}
function GhApi($method, $path) {
    $script:remoteReads++
    $base = $path.Substring(("repos/$Repo/contents/").Length)
    foreach ($file in $script:remoteFiles.Keys) {
        if ($file.StartsWith("$base/")) {
            [pscustomobject]@{ type = "file"; name = ($file.Substring($base.Length + 1)); sha = (GitBlobId $script:remoteFiles[$file]) }
        }
    }
}
function Export-Dir($id) { return Join-Path $ScriptDir ("export\" + $id) }
function Local-Text($id, $name) {
    $path = Join-Path (Export-Dir $id) $name
    if (Test-Path -LiteralPath $path -PathType Leaf) { return [IO.File]::ReadAllText($path) }
    return $null
}
function Assert-LocalCoherent($id) {
    $manifest = (Local-Text $id "manifest.json") | ConvertFrom-Json
    foreach ($name in $manifest.files.PSObject.Properties.Name) {
        Assert-Test ((Sha256Hex (Local-Text $id $name)) -eq $manifest.files.$name) "local $name matches the local manifest"
    }
    $stray = @(Get-ChildItem -LiteralPath (Export-Dir $id) -Filter "events-*.json" | Where-Object { -not $manifest.files.PSObject.Properties[$_.Name] })
    Assert-Test ($stray.Count -eq 0) "no stray local event chunks"
}
function Remote-Meta($id) { return $script:remoteFiles["test/$id/metadata.json"] | ConvertFrom-Json }

$events = @(@{ seq = 1; type = "session_start"; data = @{} }, @{ seq = 2; type = "native_hello"; data = @{ proto = 1; build = "0.8.3" } })
$install083 = [ordered]@{ status = "read"; version = "0.8.3"; serial = 1795892367; modifiedAt = 1795900000 }
$install084 = [ordered]@{ status = "read"; version = "0.8.4"; serial = 1796000000; modifiedAt = 1796000000 }

try {
    # 1. Multiple observed builds
    Test-Case "multiple builds: no single-build attribution in metadata, summary or association" {
        Reset-Remote
        $script:Installation = $install083
        $db = @{ sessions = @{ "builds-fixture" = @{ status = "completed"; startedAt = 1795915939; gameBuild = "0.8.3"; gameProto = 1
            gameBuilds = @("0.8.3", "0.8.4"); gameBuildChanged = $true; events = $events } } }
        $null = Process-DiagnosticSession "builds-fixture" $false
        $meta = Remote-Meta "builds-fixture"
        Assert-Test (-not $meta.PSObject.Properties["gameBuild"]) "no single gameBuild is exported"
        Assert-Test ((@($meta.gameBuilds) -join ",") -eq "0.8.3,0.8.4" -and $meta.gameBuildChanged) "every observed build is exported in order"
        Assert-Test ($meta.installation.association -eq "multiple_builds" -and $meta.installation.associationBasis -eq "runtime_handshake") "the installation is not associated"
        $summary = $script:remoteFiles["test/builds-fixture/summary.md"]
        Assert-Test ($summary -like "*Game builds (runtime-reported, server handshake): 0.8.3, 0.8.4; the build changed*") "the summary lists both builds"
        Assert-Test ($summary -notlike "*same_installation*" -and $summary -notlike "*Game build (*") "the summary has no single-build attribution"
    }
    Test-Case "multiple builds: older sessions recover later builds from handshake events" {
        $legacy = @{ gameBuild = "0.8.3"; gameBuildChanged = $true; startedAt = 1795915939
            events = @($events[0], $events[1], @{ seq = 3; type = "native_hello"; data = @{ proto = 1; build = "0.8.4" } }) }
        $builds = Get-ObservedBuilds $legacy
        Assert-Test (($builds -join ",") -eq "0.8.3,0.8.4") "the later build comes from the handshake event"
        $flagOnly = @{ gameBuild = "0.8.3"; gameBuildChanged = $true; startedAt = 1795915939; events = @($events[0]) }
        $evidence = Get-InstallationEvidence $flagOnly $install083
        Assert-Test ($evidence.association -eq "multiple_builds") "a change flag alone still blocks same_installation"
        $single = Get-InstallationEvidence @{ gameBuild = "0.8.3"; startedAt = 1795915939; events = $events } $install083
        Assert-Test ($single.association -eq "same_installation") "a single build keeps the existing association"
    }
    Test-Case "multiple builds: a flagged session with one known build exports a qualified list" {
        Reset-Remote
        $script:Installation = $install083
        $db = @{ sessions = @{ "flag-fixture" = @{ status = "completed"; startedAt = 1795915939; gameBuild = "0.8.3"; gameBuildChanged = $true; events = @($events[0]) } } }
        $null = Process-DiagnosticSession "flag-fixture" $false
        $meta = Remote-Meta "flag-fixture"
        Assert-Test (-not $meta.PSObject.Properties["gameBuild"] -and @($meta.gameBuilds).Count -eq 1 -and $meta.gameBuildChanged) "the single known build stays qualified by the change flag"
    }
    Test-Case "segment start: a later part is judged from the capture start" {
        $part = @{ gameBuild = "0.8.3"; segment = 2; captureStartedAt = 1795850000; startedAt = 1795950000; events = $events }
        Assert-Test ((Get-InstallationEvidence $part $install083).association -eq "version_match") "a manifest changed after the capture start is not the session's"
        $legacyPart = @{ gameBuild = "0.8.3"; segment = 2; startedAt = 1795950000; events = $events }
        Assert-Test ((Get-InstallationEvidence $legacyPart $install083).association -eq "version_match") "a later part without the capture start gets no same_installation"
        $head = @{ gameBuild = "0.8.3"; segment = 1; startedAt = 1795950000; events = $events }
        Assert-Test ((Get-InstallationEvidence $head $install083).association -eq "same_installation") "the first part still uses its own start"
    }

    # 2. Damaged or missing original metadata during a repair
    function New-RepairFixture($id) {
        Reset-Remote
        $script:Installation = $install083
        $script:db = @{ sessions = @{ $id = @{ status = "completed"; startedAt = 1795915939; gameBuild = "0.8.3"; gameProto = 1; events = $events } } }
        $db = $script:db
        $null = Process-DiagnosticSession $id $false
        $script:originalMeta = $script:remoteFiles["test/$id/metadata.json"]
        $script:originalSummary = $script:remoteFiles["test/$id/summary.md"]
        $script:Installation = $install084
        $script:VerifiedIndex = @{}
        $script:remoteFiles["test/$id/events-001.json"] = "damaged"
    }
    Test-Case "repair: original metadata is recovered from a local export copy that matches the remote manifest" {
        New-RepairFixture "repair-local"
        $db = $script:db
        $script:remoteFiles.Remove("test/repair-local/metadata.json")
        $result = Process-DiagnosticSession "repair-local" $false
        Assert-Test ($result.Status -eq "recovered") "the damaged copy is repaired"
        Assert-Test ($script:remoteFiles["test/repair-local/metadata.json"] -eq $script:originalMeta) "the original metadata is restored byte for byte"
        Assert-Test ((Remote-Meta "repair-local").installation.association -eq "same_installation") "the original attribution survives"
    }
    Test-Case "repair: missing original metadata is marked unavailable, never replaced by the current installation" {
        New-RepairFixture "repair-missing"
        $db = $script:db
        foreach ($name in @("metadata.json", "summary.md")) {
            $script:remoteFiles.Remove("test/repair-missing/$name")
            Remove-Item -LiteralPath (Join-Path (Export-Dir "repair-missing") $name) -Force
        }
        $null = Process-DiagnosticSession "repair-missing" $false
        $text = $script:remoteFiles["test/repair-missing/metadata.json"]
        $meta = $text | ConvertFrom-Json
        Assert-Test ($meta.installation.status -eq "original_unavailable" -and $meta.installation.reason -eq "missing") "the original attribution is marked unavailable"
        Assert-Test (-not $meta.installation.PSObject.Properties["serial"] -and $text -notlike "*0.8.4*" -and $text -notlike "*1796000000*") "the current installation is not written as history"
        Assert-Test ($meta.gameBuild -eq "0.8.3") "the session's own runtime build is still exported"
        $summary = $script:remoteFiles["test/repair-missing/summary.md"]
        Assert-Test ($summary -like "*Installation at original upload: unavailable (original metadata missing)*" -and $summary -notlike "*0.8.4*") "the summary says the attribution is unavailable"
        $manifest = $script:remoteFiles["test/repair-missing/manifest.json"] | ConvertFrom-Json
        foreach ($name in $manifest.files.PSObject.Properties.Name) {
            Assert-Test ((Sha256Hex $script:remoteFiles["test/repair-missing/$name"]) -eq $manifest.files.$name) "the repaired manifest matches $name"
        }
        Assert-LocalCoherent "repair-missing"
    }
    Test-Case "repair: corrupted original metadata without a matching local copy is marked corrupted" {
        New-RepairFixture "repair-corrupt"
        $db = $script:db
        $script:remoteFiles["test/repair-corrupt/metadata.json"] = '{"sessionId":"repair-corrupt"'
        WriteExactText (Join-Path (Export-Dir "repair-corrupt") "metadata.json") "local edit"
        $null = Process-DiagnosticSession "repair-corrupt" $false
        $meta = Remote-Meta "repair-corrupt"
        Assert-Test ($meta.installation.status -eq "original_unavailable" -and $meta.installation.reason -eq "corrupted") "a corrupted original is reported as such"
        Assert-Test ($script:remoteFiles["test/repair-corrupt/summary.md"] -eq $script:originalSummary) "the verified original summary is kept"
    }

    Test-Case "repair: a lost summary is rebuilt from the kept original metadata" {
        New-RepairFixture "repair-summary"
        $db = $script:db
        $script:remoteFiles.Remove("test/repair-summary/summary.md")
        Remove-Item -LiteralPath (Join-Path (Export-Dir "repair-summary") "summary.md") -Force
        $null = Process-DiagnosticSession "repair-summary" $false
        $summary = $script:remoteFiles["test/repair-summary/summary.md"]
        Assert-Test ($script:remoteFiles["test/repair-summary/metadata.json"] -eq $script:originalMeta) "the original metadata is kept"
        Assert-Test ($summary -like "*Installation manifest at upload: 0.8.3, serial 1795892367*" -and $summary -notlike "*0.8.4*") "the summary shows the original installation"
        $older = [pscustomobject]@{ installation = [pscustomobject]@{ status = "read"; version = "0.8.3"; serial = 1; association = "same_installation" } }
        Assert-Test ((Format-ProvenanceSummary $older) -like "*same_installation (basis not recorded by the helper that first uploaded this session)*") "metadata from an older helper is not given a basis it never recorded"
    }

    # 3. Local exports of sessions verified remotely after a game update
    function New-VerifiedFixture($id) {
        Reset-Remote
        $script:Installation = $install083
        $script:db = @{ sessions = @{ $id = @{ status = "completed"; startedAt = 1795915939; gameBuild = "0.8.3"; gameProto = 1; events = $events } } }
        $db = $script:db
        $null = Process-DiagnosticSession $id $false
        $script:originalMeta = $script:remoteFiles["test/$id/metadata.json"]
        $script:Installation = $install084
        $script:remoteReads = 0
        $script:remoteWrites = 0
    }
    Test-Case "local export: cold verification after an update mirrors the remote copy" {
        New-VerifiedFixture "local-cold"
        $db = $script:db
        $script:VerifiedIndex = @{}
        Remove-Item -LiteralPath (Export-Dir "local-cold") -Recurse -Force
        $result = Process-DiagnosticSession "local-cold" $false
        Assert-Test ($result.Status -eq "verified" -and $script:remoteWrites -eq 0) "the session verifies without uploading"
        Assert-Test ((Local-Text "local-cold" "metadata.json") -eq $script:originalMeta) "the local metadata is the verified original"
        Assert-Test ((Local-Text "local-cold" "manifest.json") -eq $script:remoteFiles["test/local-cold/manifest.json"]) "the local manifest is the verified remote manifest"
        Assert-LocalCoherent "local-cold"
    }
    Test-Case "local export: a warm hit with an intact export stays on one listing" {
        New-VerifiedFixture "local-warm"
        $db = $script:db
        $result = Process-DiagnosticSession "local-warm" $false
        Assert-Test ($result.Status -eq "verified" -and $script:remoteReads -eq 1 -and $script:remoteWrites -eq 0) "one listing, no writes"
    }
    Test-Case "local export: a warm hit restores a missing local file from the remote copy" {
        New-VerifiedFixture "local-restore"
        $db = $script:db
        Remove-Item -LiteralPath (Join-Path (Export-Dir "local-restore") "metadata.json") -Force
        WriteExactText (Join-Path (Export-Dir "local-restore") "events-009.json") "[]"
        $result = Process-DiagnosticSession "local-restore" $false
        Assert-Test ($result.Status -eq "verified" -and $script:remoteWrites -eq 0) "the session verifies without uploading"
        Assert-Test ((Local-Text "local-restore" "metadata.json") -eq $script:originalMeta) "the restored metadata is the uploaded original"
        Assert-LocalCoherent "local-restore"
    }

    # 5. Segment chains, interrupted uploads and retained uploaded sessions
    Test-Case "segment chain: retained, uploaded, missing and inconsistent predecessors are distinguished" {
        Reset-Remote
        $script:Installation = $null
        $part = { param($id, $segment, $previous, $seqBase, $seq) @{ status = "completed"; startedAt = 1795915939; captureId = "cap"; segment = $segment
            previous = $previous; seqBase = $seqBase; seq = $seq; events = $events } }
        $db = @{ sessions = @{
            "cap-s03" = (& $part "cap-s03" 3 "cap-s02" 5400 2700)
            "cap-s04" = (& $part "cap-s04" 4 "cap-s03" 8100 2700)
            "cap-s05" = (& $part "cap-s05" 5 "cap-s04" 9999 2700)
            "cap-s06" = (& $part "cap-s06" 6 $null 13500 2700)
            "up-s02" = @{ status = "completed"; captureId = "up"; segment = 2; previous = "up"; seqBase = 2700; seq = 5; events = $events }
            "idx-s02" = @{ status = "completed"; captureId = "idx"; segment = 2; previous = "idx"; seqBase = 2700; seq = 5; events = $events }
            "solo" = @{ status = "completed"; events = $events }
            "head" = @{ status = "completed"; captureId = "head"; segment = 1; seqBase = 0; seq = 2700; events = $events }
        } }
        $script:remoteFiles["test/up/manifest.json"] = "{}"
        $script:VerifiedIndex["idx"] = [pscustomobject]@{ fingerprint = "x"; manifest = "y"; files = [pscustomobject]@{} }
        $expected = [ordered]@{
            "cap-s03" = "gap:previous_missing"; "cap-s04" = "previous_retained:"; "cap-s05" = "gap:offset_mismatch"; "cap-s06" = "gap:link_missing"
            "up-s02" = "previous_uploaded:"; "idx-s02" = "previous_uploaded:"; "head" = "first:"
        }
        foreach ($id in $expected.Keys) {
            $result = Process-DiagnosticSession $id $false
            $chain = (Remote-Meta $id).segmentChain
            Assert-Test ("$($chain.status):$($chain.reason)" -eq $expected[$id]) "$id chain is $($expected[$id]) (got $($chain.status):$($chain.reason))"
            Assert-Test ($result.Chain.status -eq $chain.status) "$id reports its chain to the caller"
        }
        Assert-Test ($script:remoteFiles["test/cap-s03/summary.md"] -like "*Segment 3 of capture cap; GAP (previous_missing) before this part: the capture is incomplete*") "the summary reports the gap"
        Assert-Test ($script:remoteFiles["test/cap-s04/summary.md"] -like "*previous part cap-s03 retained with continuous offsets*") "the summary reports a retained predecessor"
        $null = Process-DiagnosticSession "solo" $false
        Assert-Test (-not (Remote-Meta "solo").PSObject.Properties["segmentChain"]) "an unsegmented session has no chain"
        $db.sessions.Remove("cap-s03")
        $script:remoteReads = 0
        $result = Process-DiagnosticSession "cap-s04" $false
        Assert-Test ($result.Status -eq "verified" -and $script:remoteReads -eq 1) "a later eviction keeps the uploaded part on the one-listing path"
    }
    Test-Case "interrupted upload: a resumed upload publishes the manifest over identical data" {
        Reset-Remote
        $script:Installation = $install083
        $db = @{ sessions = @{ "resume-fixture" = @{ status = "completed"; startedAt = 1795915939; gameBuild = "0.8.3"; events = $events } } }
        $null = Process-DiagnosticSession "resume-fixture" $false
        $script:remoteFiles.Remove("test/resume-fixture/manifest.json")
        $script:VerifiedIndex = @{}
        $script:remoteWrites = 0
        $result = Process-DiagnosticSession "resume-fixture" $false
        Assert-Test ($result.Status -eq "uploaded" -and $script:remoteWrites -eq 1) "only the manifest is written"
        $manifest = $script:remoteFiles["test/resume-fixture/manifest.json"] | ConvertFrom-Json
        foreach ($name in $manifest.files.PSObject.Properties.Name) {
            Assert-Test ((Sha256Hex $script:remoteFiles["test/resume-fixture/$name"]) -eq $manifest.files.$name) "the resumed manifest matches $name"
        }
    }
    Test-Case "retained uploads: several verified sessions cost one listing each" {
        Reset-Remote
        $script:Installation = $install083
        $db = @{ sessions = @{} }
        foreach ($id in @("kept-1", "kept-2", "kept-3")) { $db.sessions[$id] = @{ status = "completed"; startedAt = 1795915939; events = $events } }
        foreach ($id in $db.sessions.Keys) { $null = Process-DiagnosticSession $id $false }
        $script:Installation = $install084
        $script:remoteReads = 0
        $script:remoteWrites = 0
        foreach ($id in $db.sessions.Keys) { Assert-Test ((Process-DiagnosticSession $id $false).Status -eq "verified") "$id verifies" }
        Assert-Test ($script:remoteReads -eq 3 -and $script:remoteWrites -eq 0) "three listings, no writes (got $script:remoteReads reads)"
    }
} finally {
    if (Test-Path -LiteralPath $ScriptDir) {
        $resolved = (Resolve-Path -LiteralPath $ScriptDir).ProviderPath
        if ([IO.Path]::GetDirectoryName($resolved) -eq $testRoot.TrimEnd('\', '/')) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
if ($script:failures -gt 0) { throw "$script:failures provenance case(s) failed" }
Write-Host "PASS: diagnostic provenance and segment chains"
