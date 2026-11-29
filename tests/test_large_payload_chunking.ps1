# Regression test for byte-size event chunking with payloads over 1 MB.
# Run on Windows:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\test_large_payload_chunking.ps1
$ErrorActionPreference = "Stop"

$helper = Join-Path $PSScriptRoot "..\tools\diagnostics-helper\Upload-Diagnostics.ps1"
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($helper, [ref]$tokens, [ref]$errors)
if ($errors -and $errors.Count -gt 0) { throw "Helper parse failed: $($errors[0].Message)" }

function Assert-Test($condition, $message) {
    if (-not $condition) { throw "ASSERT FAILED: $message" }
}

$wanted = @("ConvertTo-SortedValue", "New-EventChunks", "Process-DiagnosticSession", "WriteExactText", "Sha256Hex", "GitBlobId", "Test-VerifiedDirectory")
$wanted += "SkipWs", "ParseString", "ParseValue", "ParseTable", "ParseDiagnostics"
$wanted += "Get-VersionCore", "Get-ObservedBuilds", "Get-InstallationEvidence", "Get-SegmentChain", "Format-ProvenanceSummary", "Write-LocalExport"
$functions = $ast.FindAll({
    param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst]
}, $true)
foreach ($fn in $functions) {
    if ($wanted -contains $fn.Name) {
        . ([scriptblock]::Create($fn.Extent.Text))
    }
}

$parsed = ParseDiagnostics 'SurvivorUIRebornDiagnostics={title="first\nsecond", value = -7.5e-2, order={"one","two"}, ready=true, pending=false}'
Assert-Test ($parsed.title -eq "first`nsecond" -and $parsed.order[1] -eq "two") "fast parser retains strings, escape handling and positional fields"
Assert-Test ($parsed.value -eq -0.075 -and $parsed.ready -and -not $parsed.pending) "fast parser retains scalar types"
$longField = "field_" + ("a" * 100)
$parsed = ParseDiagnostics ("SurvivorUIRebornDiagnostics={ " + $longField + (" " * 100) + "=42, flags={true,false} }")
Assert-Test ($parsed[$longField] -eq 42 -and $parsed.flags[0] -and -not $parsed.flags[1]) "field lookahead preserves long keys and bare boolean values"

# Calibration events as the client writes them: compact comma rows, negative
# tenths, false for an absent previous value and nested edge lists.
$calibration = @'
SurvivorUIRebornDiagnostics = {
	["sessions"] = {
		["calibration"] = {
			["events"] = {
				{
					["type"] = "combat_window",
					["data"] = {
						["before"] = {
							["skills"] = {
								"686,0,6,621,101,106,1,103,0,2", -- [1]
								"melee,1,1,880,880,880,0,0,0,1", -- [2]
							},
							["from"] = 804.4,
						},
						["sample"] = {
							"-0.1,686,0,9020,0,0,2", -- [1]
						},
					},
					["seq"] = 1,
				}, -- [1]
				{
					["type"] = "effect_edge",
					["data"] = {
						["edges"] = {
							{
								["edge"] = "end",
								["spell"] = 47241,
								["expected"] = -0.4,
							}, -- [1]
						},
					},
					["seq"] = 2,
				}, -- [2]
				{
					["type"] = "native_stats",
					["data"] = {
						["previous"] = {
							["luck"] = false,
							["cdr"] = 24,
						},
					},
					["seq"] = 3,
				}, -- [3]
			},
		},
	},
}
'@
$parsed = ParseDiagnostics $calibration
$calibrationEvents = @($parsed.sessions["calibration"].events)
Assert-Test ($calibrationEvents[0].data.before.skills[1] -eq "melee,1,1,880,880,880,0,0,0,1") "compact combat rows stay strings"
Assert-Test ($calibrationEvents[0].data.sample[0] -eq "-0.1,686,0,9020,0,0,2") "a single-row sample stays a list"
Assert-Test ($calibrationEvents[1].data.edges[0].expected -eq -0.4 -and $calibrationEvents[1].data.edges[0].spell -eq 47241) "edge lists keep negative tenths and spell IDs"
Assert-Test ($calibrationEvents[2].data.previous.luck -eq $false -and $calibrationEvents[2].data.previous.cdr -eq 24) "previous values keep false for an absent field"
$calibrationJson = (New-EventChunks $calibrationEvents 524288) -join ""
Assert-Test ($calibrationJson.Contains('"skills":["686,0,6,621,101,106,1,103,0,2","melee,1,1,880,880,880,0,0,0,1"]')) "compact rows export as a JSON string array"

$payload = "x" * 12000
$events = @()
for ($i = 1; $i -le 200; $i++) {
    $events += ,@{ seq = $i; type = "synthetic"; data = @{ text = $payload } }
}
$totalBytes = [System.Text.Encoding]::UTF8.GetByteCount((ConvertTo-SortedValue ([object[]]@($events)) | ConvertTo-Json -Depth 30 -Compress))
Assert-Test ($totalBytes -gt 1048576) "synthetic payload must exceed 1 MB"

$chunks = New-EventChunks $events 524288
Assert-Test ($chunks.Count -gt 1) "payload over 1 MB must produce multiple chunks"
$parsed = @()
foreach ($chunk in $chunks) {
    $bytes = [System.Text.Encoding]::UTF8.GetByteCount($chunk)
    Assert-Test ($bytes -le 524288) "chunk must not exceed 512 KiB (got $bytes)"
    # Windows PowerShell writes a decoded JSON array as one pipeline object.
    $chunkEvents = ConvertFrom-Json -InputObject $chunk
    $parsed += @($chunkEvents)
}
Assert-Test ($parsed.Count -eq 200) "all events must survive chunking"
for ($i = 0; $i -lt $parsed.Count; $i++) {
    Assert-Test ($parsed[$i].seq -eq ($i + 1)) "event sequence must remain continuous"
}

Write-Host "PASS: large payload chunking regression test"

# Exercise manifest creation and duplicate verification without network access.
$testRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$ScriptDir = Join-Path $testRoot ("sui-diagnostics-" + [guid]::NewGuid().ToString("N"))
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
$db = @{ sessions = @{
    "truncated-fixture" = @{ status = "completed"; truncated = $true; events = $events; dropped = @{ tooltip = 2; guardian_lairs = 7 } }
    "legacy-fixture" = @{ status = "completed"; events = @($events[0]) }
} }
try {
    $result = Process-DiagnosticSession "truncated-fixture" $false
    Assert-Test ($result.Status -eq "uploaded") "synthetic export should verify"
    $base = "test/truncated-fixture"
    $metadata = $script:remoteFiles["$base/metadata.json"] | ConvertFrom-Json
    $manifest = $script:remoteFiles["$base/manifest.json"] | ConvertFrom-Json
    Assert-Test ($metadata.dropped.tooltip -eq 2 -and $metadata.dropped.guardian_lairs -eq 7) "drop counters should survive export"
    Assert-Test ($manifest.files.'metadata.json' -eq (Sha256Hex $script:remoteFiles["$base/metadata.json"])) "manifest should hash new metadata"
    $script:remoteReads = 0
    $script:remoteWrites = 0
    $warm = [Diagnostics.Stopwatch]::StartNew()
    $result = Process-DiagnosticSession "truncated-fixture" $false
    Assert-Test ($result.Status -eq "verified") "previously verified directory should skip data downloads"
    Assert-Test ($script:remoteReads -eq 1 -and $script:remoteWrites -eq 0) "warm verification should use one directory request"
    Write-Host "Warm verification: $($warm.ElapsedMilliseconds) ms, $script:remoteReads remote list"
    $script:VerifiedIndex.Remove("truncated-fixture")
    $script:remoteReads = 0
    $cold = [Diagnostics.Stopwatch]::StartNew()
    $result = Process-DiagnosticSession "truncated-fixture" $false
    Assert-Test ($result.Status -eq "verified" -and $script:remoteReads -gt 1) "cold verification still reads and hashes every declared file"
    Write-Host "Cold verification: $($cold.ElapsedMilliseconds) ms, $script:remoteReads remote file reads"
    $script:remoteFiles["$base/events-001.json"] = "changed"
    $result = Process-DiagnosticSession "truncated-fixture" $false
    Assert-Test ($result.Status -eq "recovered") "a changed remote blob must be repaired through full SHA-256 verification"
    Assert-Test ((Sha256Hex $script:remoteFiles["$base/events-001.json"]) -eq $manifest.files.'events-001.json') "repaired remote blob must match the manifest"
    Assert-Test ((GitBlobId "test`n") -eq "9daeafb9864cf43055ae93beb0afd6c7d144bfa4") "Git blob SHA matches the transport"
    $null = Process-DiagnosticSession "legacy-fixture" $false
    $legacyMetadata = $script:remoteFiles["test/legacy-fixture/metadata.json"] | ConvertFrom-Json
    Assert-Test (-not $legacyMetadata.PSObject.Properties["dropped"]) "legacy sessions may omit drop counts"
    Write-Host "PASS: diagnostic metadata and manifest regression test"
} finally {
    if (Test-Path -LiteralPath $ScriptDir) {
        $resolved = (Resolve-Path -LiteralPath $ScriptDir).ProviderPath
        if ([IO.Path]::GetDirectoryName($resolved) -eq $testRoot.TrimEnd('\')) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
