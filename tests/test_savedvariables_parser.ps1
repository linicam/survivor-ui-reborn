# The compiled SavedVariables reader must return exactly what the script
# parser returns, value for value and type for type, and leave every input it
# cannot match to the script parser. The compiled sort must do the same for
# ConvertTo-SortedValue.
# Run on Windows:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\test_savedvariables_parser.ps1
$ErrorActionPreference = "Stop"

$helper = Join-Path $PSScriptRoot "..\tools\diagnostics-helper\Upload-Diagnostics.ps1"
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($helper, [ref]$tokens, [ref]$errors)
if ($errors -and $errors.Count -gt 0) { throw "Helper parse failed: $($errors[0].Message)" }
$wanted = @("SkipWs", "ParseString", "ParseValue", "ParseTable", "ParseDiagnostics", "ConvertTo-SortedValue")
foreach ($fn in $ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
    if ($wanted -contains $fn.Name) { . ([scriptblock]::Create($fn.Extent.Text)) }
}
function Fail($msg) { throw "FAIL: $msg" }

function Assert-Test($condition, $message) {
    if (-not $condition) { throw "ASSERT FAILED: $message" }
}

function Assert-Same($expected, $actual, $path) {
    if ([object]::ReferenceEquals($expected, $null) -or [object]::ReferenceEquals($actual, $null)) {
        Assert-Test ([object]::ReferenceEquals($expected, $null) -and [object]::ReferenceEquals($actual, $null)) "$path is null on one side only"
        return
    }
    Assert-Test ($expected.GetType() -eq $actual.GetType()) "$path is $($expected.GetType().Name) and $($actual.GetType().Name)"
    if ($expected -is [System.Collections.IDictionary]) {
        Assert-Test ($expected.Count -eq $actual.Count) "$path has $($expected.Count) and $($actual.Count) keys"
        foreach ($key in @($expected.Keys)) {
            Assert-Test ($actual.Contains($key)) "$path lacks key $key"
            Assert-Same $expected[$key] $actual[$key] "$path.$key"
        }
    } elseif ($expected -is [array]) {
        Assert-Test ($expected.Length -eq $actual.Length) "$path has $($expected.Length) and $($actual.Length) items"
        for ($n = 0; $n -lt $expected.Length; $n++) { Assert-Same $expected[$n] $actual[$n] "$path[$n]" }
    } else {
        Assert-Test ($expected.Equals($actual)) "$path is '$expected' and '$actual'"
    }
}

function Read-Compiled($text) {
    $start = $text.IndexOf("=", $text.IndexOf("SurvivorUIRebornDiagnostics")) + 1
    return ,([SurvivorUIDiagnostics.LuaData]::Parse($text, $start))
}

# The first parse compiles the reader; a client that cannot compile it still
# parses, so the type is checked explicitly.
$first = ParseDiagnostics 'SurvivorUIRebornDiagnostics = { ready = true }'
Assert-Test ($first.ready -eq $true) "first parse"
Assert-Test ("SurvivorUIDiagnostics.LuaData" -as [type]) "compiled reader is available"

$cases = @(
    'SurvivorUIRebornDiagnostics={title="first\nsecond", value = -7.5e-2, order={"one","two"}, ready=true, pending=false}',
    'SurvivorUIRebornDiagnostics = {
	["sessions"] = {
		["s-1"] = {
			["events"] = {
				{ ["seq"] = 1, ["type"] = "tooltip", ["data"] = { ["lines"] = { "Upgrades: +10% damage" } } }, -- [1]
				{ ["seq"] = 2, ["t"] = 12.25, ["data"] = { ["rows"] = { "1,-0.5,false", "2,3.25,7" } } }, -- [2]
			},
			["status"] = "completed",
		},
	},
	["order"] = { "s-1" },
}',
    'SurvivorUIRebornDiagnostics = { "a\"b", ''single \'' quote'', "back\\slash", "tab\there", "cr\rlf", "\65\066\0677", "\N\T\R", "\q\z", "中文文本", "Проклятие", "" }',
    'SurvivorUIRebornDiagnostics = { 0, -0, 7, -12, 3.5, -0.125, 1e+20, 2.5E-7, 123456789012345678901, -9223372036854775808, 9223372036854775807 }',
    'SurvivorUIRebornDiagnostics = { [1] = "a", [3] = "c", [5] = "e" }',
    'SurvivorUIRebornDiagnostics = { "p1", "p2", [2] = "n2", [4] = "n4" }',
    'SurvivorUIRebornDiagnostics = { "p1", name = "x", [1] = "n1", [7] = "n7", ["2"] = "s2" }',
    'SurvivorUIRebornDiagnostics = { ["Name"] = 1, name = 2, NAME = 3 }',
    'SurvivorUIRebornDiagnostics = { true = 1, false = 2, nil_value = nil, list = { true, false, nil, 4 } }',
    'SurvivorUIRebornDiagnostics = { 1 2 {3} "four"; five = 5; }',
    'SurvivorUIRebornDiagnostics = { -- a comment
	a = 1, -- trailing
	-- full line
	b = { }, c = {{{{}}}} }',
    ('SurvivorUIRebornDiagnostics = { ' + ("field_" + ("a" * 100)) + (" " * 100) + '=42, flags={true,false} }')
)
foreach ($case in $cases) {
    Assert-Same (ParseDiagnostics $case -ScriptParser) (Read-Compiled $case) "case"
}

# Inputs the compiled reader leaves to the script parser: keys it cannot
# convert the same way, and text the script parser rejects with its own message.
foreach ($case in @(
    'SurvivorUIRebornDiagnostics = { [nil] = 1, 2 }',
    'SurvivorUIRebornDiagnostics = { [true] = 1, [2.5] = 2 }'
)) {
    $threw = $false
    try { [void](Read-Compiled $case) } catch { $threw = $true }
    Assert-Test $threw "compiled reader refuses $case"
    Assert-Same (ParseDiagnostics $case -ScriptParser) (ParseDiagnostics $case) "fallback"
}
foreach ($case in @(
    @('SurvivorUIRebornDiagnostics = { "open }', "Unterminated string"),
    @('SurvivorUIRebornDiagnostics = { a = 1', "Unterminated table"),
    @('SurvivorUIRebornDiagnostics = { a = @ }', "Unexpected token"),
    @('SurvivorUIRebornDiagnostics = { [1 = 2 }', "Expected ]")
)) {
    $message = $null
    try { [void](ParseDiagnostics $case[0]) } catch { $message = $_.Exception.Message }
    Assert-Test ($message -like "FAIL: *$($case[1])*") "fallback reports '$($case[1])' for $($case[0]): $message"
}
$deep = 'SurvivorUIRebornDiagnostics = ' + ('{' * 33) + ('}' * 33)
$message = $null
try { [void](ParseDiagnostics $deep) } catch { $message = $_.Exception.Message }
Assert-Test ($message -like "FAIL: *32 levels*") "nesting limit"

# Generated sessions in the client's layout: tabs, a key per line, comments
# after array items, sparse numeric keys and every scalar form.
$random = New-Object System.Random 20261205
$strings = @('"plain"', '"with \"quote\""', '"back\\slash"', '"line\nbreak"', '"\65\066"', '"中文 暴击几率=17.9%"', '"Проклятие"', "'single'", '"\N"')
function New-Scalar {
    switch ($random.Next(0, 9)) {
        0 { return [string]$random.Next(-100000, 100000) }
        1 { return ($random.Next(-9999, 9999) / 8).ToString([Globalization.CultureInfo]::InvariantCulture) }
        2 { return "1e+20" }
        3 { return "true" }
        4 { return "false" }
        5 { return "123456789012345678901" }
        default { return $strings[$random.Next(0, $strings.Length)] }
    }
}
function New-Table($depth, $indent) {
    $inner = $indent + "`t"
    $lines = New-Object System.Collections.Generic.List[string]
    $count = $random.Next(0, 7)
    $shape = $random.Next(0, 3)
    for ($n = 1; $n -le $count; $n++) {
        $value = if ($depth -lt 5 -and $random.Next(0, 4) -eq 0) { New-Table ($depth + 1) $inner } else { New-Scalar }
        switch ($shape) {
            0 { $lines.Add("$inner$value, -- [$n]") }
            1 { $lines.Add("$inner[""k$($random.Next(0, 9))""] = $value,") }
            default {
                if ($random.Next(0, 2) -eq 0) { $lines.Add("$inner[$($random.Next(1, 12))] = $value,") }
                else { $lines.Add("$inner$value,") }
            }
        }
    }
    if ($lines.Count -eq 0) { return "{" + "}" }
    return "{`n" + ($lines -join "`n") + "`n$indent}"
}
$events = New-Object System.Collections.Generic.List[string]
for ($n = 1; $n -le 1500; $n++) {
    $events.Add("`t`t`t`t{`n`t`t`t`t`t[""seq""] = $n,`n`t`t`t`t`t[""data""] = $(New-Table 0 "`t`t`t`t`t"),`n`t`t`t`t}, -- [$n]")
}
$generated = "SurvivorUIRebornDiagnostics = {`n`t[""sessions""] = {`n`t`t[""g-1""] = {`n`t`t`t[""events""] = {`n" + ($events -join "`n") + "`n`t`t`t},`n`t`t},`n`t},`n`t[""order""] = { ""g-1"" },`n}"
$timer = [Diagnostics.Stopwatch]::StartNew()
$byScript = ParseDiagnostics $generated -ScriptParser
$scriptMs = $timer.ElapsedMilliseconds
$timer.Restart()
$byCompiled = Read-Compiled $generated
$compiledMs = $timer.ElapsedMilliseconds
Assert-Same $byScript $byCompiled "generated"
Assert-Test (@($byCompiled.sessions["g-1"].events).Count -eq 1500) "generated event count"
Write-Host "Generated $([Math]::Round($generated.Length / 1024)) KiB: script parser $scriptMs ms, compiled reader $compiledMs ms"

# The compiled sort must serialize exactly as the script sort, and leave every
# value it cannot order the same way to it.
function Get-SortedJson($value, [switch]$ScriptOnly) {
    return (ConvertTo-SortedValue $value -ScriptOnly:$ScriptOnly | ConvertTo-Json -Depth 30 -Compress)
}
foreach ($case in $cases) {
    $parsed = Read-Compiled $case
    Assert-Test ((Get-SortedJson $parsed -ScriptOnly) -ceq (Get-SortedJson $parsed)) "sorted JSON for $case"
}
$generatedEvents = @($byCompiled.sessions["g-1"].events)
$timer.Restart()
$scriptJson = foreach ($event in $generatedEvents) { Get-SortedJson $event -ScriptOnly }
$scriptMs = $timer.ElapsedMilliseconds
$timer.Restart()
$compiledJson = foreach ($event in $generatedEvents) { Get-SortedJson $event }
$compiledMs = $timer.ElapsedMilliseconds
Assert-Test (($scriptJson -join "`n") -ceq ($compiledJson -join "`n")) "generated sorted JSON"
Write-Host "Sorted and serialized 1500 events: script $scriptMs ms, compiled $compiledMs ms"
$colliding = New-Object System.Collections.Specialized.OrderedDictionary
$colliding.Add("b", 1)
$colliding.Add("a", 2)
$colliding.Add("A", 3)
$wrapped = [pscustomobject]@{ z = 1; list = @([pscustomobject]@{ b = 2; a = 3 }) }
foreach ($value in @($colliding, $wrapped, (@{ b = 1; a = @(2, $colliding) }))) {
    if ($value -isnot [hashtable]) {
        $threw = $false
        try { [void][SurvivorUIDiagnostics.Canonical]::Sort($value) } catch { $threw = $true }
        Assert-Test $threw "compiled sort refuses $($value.GetType().Name)"
    }
    Assert-Test ((Get-SortedJson $value -ScriptOnly) -ceq (Get-SortedJson $value)) "sort fallback for $($value.GetType().Name)"
}

Write-Host "SavedVariables parser regressions passed"
