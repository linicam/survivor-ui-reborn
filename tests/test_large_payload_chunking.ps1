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

$wanted = @("ConvertTo-SortedValue", "New-EventChunks", "Process-DiagnosticSession", "WriteExactText", "Sha256Hex", "GitBlobId", "Test-VerifiedDirectory", "Confirm-RemoteFile", "Get-SessionKey", "Complete-VerifiedSession", "Save-VerifiedIndex")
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

# Research events as the client writes them: window completeness, per-source
# series with blow times and per-target ticks, batched sample rows and edges.
$research = @'
SurvivorUIRebornDiagnostics = {
	["sessions"] = {
		["research"] = {
			["events"] = {
				{
					["type"] = "combat_window",
					["data"] = {
						["status"] = "partial",
						["reasons"] = {
							"gap", -- [1]
						},
						["loss"] = {
							["lost"] = 388,
							["gaps"] = {
								"1.95,2.4,388", -- [1]
							},
						},
						["before"] = {
							["from"] = 632.25,
							["series"] = {
								"1,melee,0,24,12036,0,0,500,502,,,3,8,3,501 502 500", -- [1]
							},
							["times"] = {
								"1,melee,0:-7.98/3 -6.98/3 -5.98/3", -- [1]
							},
							["ticks"] = {
								"0,172,1,2:-7.69 -6.69", -- [1]
							},
						},
						["counters"] = {
							["lost"] = 388,
							["fast"] = 41,
						},
					},
					["seq"] = 1,
				}, -- [1]
				{
					["type"] = "spell_cd",
					["data"] = {
						["format"] = "key,edge,cd,cdmax,at,prev,t,runTime,phase,cast",
						["rows"] = {
							"drain_life,cast,3,3.2,120.5,119.5,120.5,640.3,playing,120.3", -- [1]
						},
						["dropped"] = {
							["spacing"] = 1,
						},
					},
					["seq"] = 2,
				}, -- [2]
				{
					["type"] = "aura_log",
					["data"] = {
						["rows"] = {
							"applied,47193,0,1m,130.25,650.25,playing", -- [1]
						},
					},
					["seq"] = 3,
				}, -- [3]
				{
					["type"] = "damage_context",
					["data"] = {
						["event"] = "buffs",
						["buffs"] = "5:472411:1",
						["edges"] = {
							{
								["edge"] = "start",
								["spell"] = 47241,
								["left"] = 12,
							}, -- [1]
						},
						["runTime"] = 361.5,
					},
					["seq"] = 4,
				}, -- [4]
				{
					["type"] = "abilities_update",
					["data"] = {
						["cooldowns"] = {
							["changes"] = {
								"metamorphosis,18.9,16.4,16.4,19:offer", -- [1]
							},
							["buffs"] = "",
						},
					},
					["seq"] = 5,
				}, -- [5]
			},
		},
	},
}
'@
$parsed = ParseDiagnostics $research
$researchEvents = @($parsed.sessions["research"].events)
Assert-Test ($researchEvents[0].data.reasons.Count -eq 1 -and $researchEvents[0].data.reasons[0] -eq "gap") "a single completeness reason stays a list"
Assert-Test ($researchEvents[0].data.loss.gaps[0] -eq "1.95,2.4,388" -and $researchEvents[0].data.loss.lost -eq 388) "gap ranges and lost counts survive"
Assert-Test ($researchEvents[0].data.before.times[0] -eq "1,melee,0:-7.98/3 -6.98/3 -5.98/3") "blow time series stay strings"
Assert-Test ($researchEvents[0].data.before.series[0] -eq "1,melee,0,24,12036,0,0,500,502,,,3,8,3,501 502 500") "empty critical fields stay in the row"
Assert-Test ($researchEvents[1].data.rows[0].StartsWith("drain_life,cast,") -and $researchEvents[1].data.dropped.spacing -eq 1) "sample rows and drop reasons survive"
Assert-Test ($researchEvents[2].data.rows[0] -eq "applied,47193,0,1m,130.25,650.25,playing") "aura rows keep pseudonyms"
Assert-Test ($researchEvents[3].data.edges[0].left -eq 12 -and $researchEvents[3].data.buffs -eq "5:472411:1") "merged buff edges keep the replay signature"
Assert-Test ($researchEvents[4].data.cooldowns.buffs -eq "" -and $researchEvents[4].data.cooldowns.changes[0].EndsWith(":offer")) "cooldown changes keep empty strings"
$researchJson = (New-EventChunks $researchEvents 524288) -join ""
Assert-Test ($researchJson.Contains('"times":["1,melee,0:-7.98/3 -6.98/3 -5.98/3"]')) "time series export as a JSON string array"
Assert-Test ($researchJson.Contains('"reasons":["gap"]')) "reasons export as a JSON array"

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
    $chunker = ${function:New-EventChunks}
    function New-EventChunks { throw "an unchanged completed session must not be rebuilt" }
    $result = Process-DiagnosticSession "truncated-fixture" $false
    Set-Item function:New-EventChunks $chunker
    Assert-Test ($result.Status -eq "verified" -and $result.EventCount -eq $events.Count -and $null -ne $result.RunCount) "the session key skips the export rebuild"
    $keyed = Get-SessionKey $db.sessions["truncated-fixture"]
    Assert-Test ($keyed -ne (Get-SessionKey @{ status = "completed"; truncated = $true; events = @($events | Select-Object -First ($events.Count - 1)) })) "another event count is another key"
    Assert-Test ($keyed -ne (Get-SessionKey @{ status = "active"; truncated = $true; events = $events })) "a session still recording is another key"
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

    # The batched path against an in-memory Git Data API: one tree read at the
    # start, one commit for every new session, verification by blob id.
    foreach ($fn in $functions) {
        if (@("GetRemoteText", "PutFile", "Publish-Staged", "Initialize-RemoteTree", "Read-RemoteBlob") -contains $fn.Name) {
            . ([scriptblock]::Create($fn.Extent.Text))
        }
    }
    $script:git = @{ blobs = @{}; trees = @{ "t0" = @{} }; commits = @{ "c0" = "t0" }; ref = "c0"; calls = 0; next = 0 }
    function Resolve-GitTree($sha) { if ($script:git.commits.ContainsKey($sha)) { return $script:git.commits[$sha] } return $sha }
    function GhApi($method, $path, $body) {
        $script:git.calls++
        $git = $script:git
        if ($method -eq "GET" -and $path -eq "repos/$Repo/branches/main") {
            return [pscustomobject]@{ commit = [pscustomobject]@{ sha = $git.ref; commit = [pscustomobject]@{ tree = [pscustomobject]@{ sha = $git.commits[$git.ref] } } } }
        }
        if ($method -eq "GET" -and $path -match "/git/trees/([^?]+)\?recursive=1$") {
            $treeSha = Resolve-GitTree $Matches[1]
            $entries = @(foreach ($file in $git.trees[$treeSha].Keys) { [pscustomobject]@{ path = $file; type = "blob"; sha = $git.trees[$treeSha][$file] } })
            return [pscustomobject]@{ sha = $treeSha; truncated = $false; tree = $entries }
        }
        if ($method -eq "GET" -and $path -match "/git/blobs/(.+)$") {
            return [pscustomobject]@{ content = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($git.blobs[$Matches[1]])) }
        }
        if ($method -eq "POST" -and $path -eq "repos/$Repo/git/trees") {
            $tree = @{}
            foreach ($key in $git.trees[$body.base_tree].Keys) { $tree[$key] = $git.trees[$body.base_tree][$key] }
            foreach ($entry in $body.tree) {
                $id = GitBlobId $entry.content
                $git.blobs[$id] = $entry.content
                $tree[$entry.path] = $id
            }
            $git.next++
            $git.trees["t$($git.next)"] = $tree
            return [pscustomobject]@{ sha = "t$($git.next)" }
        }
        if ($method -eq "POST" -and $path -eq "repos/$Repo/git/commits") {
            Assert-Test ($body.parents[0] -eq $git.ref) "the commit's parent is the branch head read at the start"
            $git.next++
            $git.commits["c$($git.next)"] = $body.tree
            $git.lastMessage = $body.message
            return [pscustomobject]@{ sha = "c$($git.next)" }
        }
        throw "unexpected $method $path"
    }
    function GhApiResult($method, $path, $body) {
        $script:git.calls++
        if ($method -eq "PATCH" -and $path -eq "repos/$Repo/git/refs/heads/main" -and -not $body.force) {
            $script:git.ref = $body.sha
            return [pscustomobject]@{ Ok = $true; Error = "" }
        }
        throw "unexpected $method $path"
    }
    $db.sessions["batch-a"] = @{ status = "completed"; events = @($events[0]) }
    $db.sessions["batch-b"] = @{ status = "completed"; events = @($events[0], $events[1]) }
    $script:VerifiedIndex = @{}
    $script:Staged = [ordered]@{}
    Initialize-RemoteTree "main"
    Assert-Test ($script:git.calls -eq 2) "the remote tree costs two calls"
    $script:git.calls = 0
    $a = Process-DiagnosticSession "batch-a" $false
    $b = Process-DiagnosticSession "batch-b" $false
    Assert-Test ($a.Status -eq "uploaded" -and $b.Status -eq "uploaded" -and $script:git.calls -eq 0) "new sessions are staged without calls"
    Publish-Staged "diagnostics: batch-a, batch-b"
    Assert-Test ($script:git.calls -eq 4) "one tree, one commit, the branch move and the verifying read"
    $committed = $script:git.trees[$script:git.commits[$script:git.ref]]
    foreach ($id in @("batch-a", "batch-b")) {
        $manifest = $script:git.blobs[$committed["test/$id/manifest.json"]] | ConvertFrom-Json
        foreach ($name in $manifest.files.PSObject.Properties.Name) {
            Assert-Test ((Sha256Hex $script:git.blobs[$committed["test/$id/$name"]]) -eq $manifest.files.$name) "$id/$name is committed as its manifest states"
        }
    }
    Assert-Test ($script:Staged.Count -eq 0 -and $script:git.lastMessage -eq "diagnostics: batch-a, batch-b") "one commit names both sessions"
    $script:git.calls = 0
    $script:Staged = [ordered]@{}
    Initialize-RemoteTree "main"
    $a = Process-DiagnosticSession "batch-a" $false
    $b = Process-DiagnosticSession "batch-b" $false
    Publish-Staged "unused"
    Assert-Test ($a.Status -eq "verified" -and $b.Status -eq "verified" -and $script:git.calls -eq 2) "verified sessions cost no call beyond the tree read"
    Write-Host "PASS: batched upload regression test"

    New-Item -ItemType Directory -Force -Path $ScriptDir | Out-Null
    $indexFile = Join-Path $ScriptDir "verified-uploads.json"
    Save-VerifiedIndex $indexFile @{ "first" = $script:VerifiedIndex["batch-a"] }
    Save-VerifiedIndex $indexFile @{ "first" = $script:VerifiedIndex["batch-a"]; "second" = $script:VerifiedIndex["batch-b"] }
    $saved = Get-Content -LiteralPath $indexFile -Raw -Encoding UTF8 | ConvertFrom-Json
    Assert-Test ($saved.repository -eq $Repo -and $saved.version -eq 1) "the saved index names the repository"
    Assert-Test (@($saved.sessions.PSObject.Properties.Name | Sort-Object) -join "," -eq "first,second") "an existing index is replaced, not left as it was"
    Assert-Test ($saved.sessions.second.key -eq $script:VerifiedIndex["batch-b"].key -and $saved.sessions.second.runCount -eq $script:VerifiedIndex["batch-b"].runCount) "the replaced index keeps each session's key and run count"
    Assert-Test (@(Get-ChildItem -LiteralPath $ScriptDir -Filter "verified-uploads.json.*.tmp").Count -eq 0) "no temporary index is left behind"
    Write-Host "PASS: verification index save regression test"
} finally {
    if (Test-Path -LiteralPath $ScriptDir) {
        $resolved = (Resolve-Path -LiteralPath $ScriptDir).ProviderPath
        if ([IO.Path]::GetDirectoryName($resolved) -eq $testRoot.TrimEnd('\')) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
