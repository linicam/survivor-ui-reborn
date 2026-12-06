# Upload-Diagnostics.ps1
# Uploads the latest completed SurvivorUI Reborn diagnostic session to
# the private linicam/survivor-ui-reborn-diagnostics repository using
# the already-authenticated GitHub CLI. The SavedVariables file is
# parsed as data only (no Lua execution, no Invoke-Expression).
param([switch]$SelfTest)
$ErrorActionPreference = "Stop"
$Repo = "linicam/survivor-ui-reborn-diagnostics"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ConfigPath = Join-Path $ScriptDir "helper-config.json"
$script:NetworkCalls = 0
$script:NetworkMillis = 0
$script:VerifiedIndex = @{}
$script:Installation = $null

function Fail($msg) { Write-Host "ERROR: $msg" -ForegroundColor Red; exit 1 }

# ---------- Safe Lua-table parser (data only) ----------
$script:Src = ""
$script:Pos = 0
function SkipWs {
    while ($script:Pos -lt $script:Src.Length) {
        $c = $script:Src[$script:Pos]
        if ([char]::IsWhiteSpace($c)) { $script:Pos++ }
        elseif ($c -eq '-' -and $script:Pos + 1 -lt $script:Src.Length -and $script:Src[$script:Pos+1] -eq '-') {
            while ($script:Pos -lt $script:Src.Length -and $script:Src[$script:Pos] -ne "`n") { $script:Pos++ }
        } else { break }
    }
}
function ParseString {
    $quote = $script:Src[$script:Pos]; $script:Pos++
    $next = $script:Src.IndexOfAny([char[]]@($quote, [char]92), $script:Pos)
    if ($next -ge 0 -and $script:Src[$next] -eq $quote) {
        $value = $script:Src.Substring($script:Pos, $next - $script:Pos)
        $script:Pos = $next + 1
        return $value
    }
    $sb = New-Object System.Text.StringBuilder
    while ($script:Pos -lt $script:Src.Length) {
        $c = $script:Src[$script:Pos]
        if ($c -eq '\') {
            $script:Pos++; $e = $script:Src[$script:Pos]
            switch ($e) {
                'n' { [void]$sb.Append("`n") } 't' { [void]$sb.Append("`t") }
                'r' { [void]$sb.Append("`r") } '\' { [void]$sb.Append('\') }
                '"' { [void]$sb.Append('"') } "'" { [void]$sb.Append("'") }
                default {
                    if ($e -match '\d') {
                        $digits = ""
                        while ($script:Pos -lt $script:Src.Length -and $script:Src[$script:Pos] -match '\d' -and $digits.Length -lt 3) {
                            $digits += $script:Src[$script:Pos]; $script:Pos++
                        }
                        $script:Pos--
                        [void]$sb.Append([char][int]$digits)
                    } else { [void]$sb.Append($e) }
                }
            }
            $script:Pos++
        } elseif ($c -eq $quote) { $script:Pos++; return $sb.ToString() }
        else { [void]$sb.Append($c); $script:Pos++ }
    }
    Fail "Unterminated string in SavedVariables file."
}
function ParseValue {
    SkipWs
    $c = $script:Src[$script:Pos]
    if ($c -eq '{') { return ParseTable }
    if ($c -eq '"' -or $c -eq "'") { return ParseString }
    $scalar = $script:ScalarPattern.Match($script:Src, $script:Pos)
    if ($scalar.Success) {
        $numText = $scalar.Value
        $script:Pos += $scalar.Length
        if ($numText -ceq "true") { return $true }
        if ($numText -ceq "false") { return $false }
        if ($numText -ceq "nil") { return $null }
        $longVal = 0L
        if ([long]::TryParse($numText, [ref]$longVal)) { return $longVal }
        return [double]::Parse($numText, [Globalization.CultureInfo]::InvariantCulture)
    }
    Fail "Unexpected token at position $($script:Pos) in SavedVariables file."
}
$script:Depth = 0
function ParseTable {
    $script:Depth++
    if ($script:Depth -gt 32) { Fail "SavedVariables nesting exceeds 32 levels; refusing to parse." }
    $script:Pos++ # {
    $arr = New-Object System.Collections.ArrayList
    $map = [ordered]@{}
    $numericKeys = @{}
    $hasStringKey = $false
    while ($true) {
        SkipWs
        if ($script:Pos -ge $script:Src.Length) { Fail "Unterminated table in SavedVariables file." }
        if ($script:Src[$script:Pos] -eq '}') { $script:Pos++; break }
        $key = $null
        if ($script:Src[$script:Pos] -eq '[') {
            $script:Pos++; $key = ParseValue; SkipWs
            if ($script:Src[$script:Pos] -ne ']') { Fail "Expected ] in table key." }
            $script:Pos++; SkipWs
            if ($script:Src[$script:Pos] -ne '=') { Fail "Expected = after table key." }
            $script:Pos++
        } elseif ($script:Src[$script:Pos] -cmatch '[A-Za-z_]') {
            # On Windows PowerShell, a failed \G match can scan the remaining input.
            # Limit lookahead to the key and whitespace before its assignment.
            $fieldLength = [Math]::Min(64, $script:Src.Length - $script:Pos)
            $field = $script:FieldPattern.Match($script:Src, $script:Pos, $fieldLength)
            while (-not $field.Success -and $script:Pos + $fieldLength -lt $script:Src.Length -and
                $script:Src.Substring($script:Pos, $fieldLength) -cmatch '^[A-Za-z_][A-Za-z0-9_]*\s*\z') {
                $fieldLength = [Math]::Min($fieldLength * 2, $script:Src.Length - $script:Pos)
                $field = $script:FieldPattern.Match($script:Src, $script:Pos, $fieldLength)
            }
            if ($field.Success) {
                $key = $field.Groups[1].Value; $script:Pos += $field.Length
            }
        }
        $val = ParseValue
        if ($null -ne $key) {
            if ($key -is [long] -or $key -is [int]) { $numericKeys[[int]$key] = $val }
            else { $hasStringKey = $true; $map[[string]$key] = $val }
        } else { [void]$arr.Add($val) }
        SkipWs
        if ($script:Pos -lt $script:Src.Length -and ($script:Src[$script:Pos] -eq ',' -or $script:Src[$script:Pos] -eq ';')) { $script:Pos++ }
    }
    $script:Depth--
    if (-not $hasStringKey) {
        # Pure array: positional entries plus explicit numeric keys.
        foreach ($k in ($numericKeys.Keys | Sort-Object)) {
            while ($arr.Count -lt $k - 1) { [void]$arr.Add($null) }
            if ($arr.Count -eq $k - 1) { [void]$arr.Add($numericKeys[$k]) } else { $arr[$k - 1] = $numericKeys[$k] }
        }
        return ,$arr.ToArray()
    }
    foreach ($k in $numericKeys.Keys) { $map[[string]$k] = $numericKeys[$k] }
    for ($i = 0; $i -lt $arr.Count; $i++) { $map[[string]($i + 1)] = $arr[$i] }
    return $map
}
# The script parser above costs Windows PowerShell 5.1 about 0.7 ms a value:
# ten full sessions (about 450,000 values) took 310 s. The compiled reader
# follows the same grammar and returns the same types. It throws wherever its
# result could differ, and the script parser then reads the file as before.
function ParseDiagnostics($text, [switch]$ScriptParser) {
    $idx = $text.IndexOf("SurvivorUIRebornDiagnostics")
    if ($idx -lt 0) { Fail "SurvivorUIRebornDiagnostics not found in the selected file." }
    $eq = $text.IndexOf("=", $idx)
    if ($eq -lt 0) { Fail "Expected diagnostic table assignment in SavedVariables." }
    if (-not $ScriptParser) {
        if (-not ("SurvivorUIDiagnostics.LuaData" -as [type])) {
            # C# 5 only: Windows PowerShell 5.1 compiles this with the .NET Framework csc.
            try {
                Add-Type -Language CSharp -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Collections.Specialized;
using System.Globalization;
using System.Text;

namespace SurvivorUIDiagnostics
{
    public static class LuaData
    {
        public static object Parse(string source, int position)
        {
            return new Reader(source, position).Value();
        }

        private sealed class Reader
        {
            private readonly string s;
            private int i;
            private int depth;

            public Reader(string source, int position)
            {
                s = source;
                i = position;
            }

            private Exception Error(string message)
            {
                return new FormatException(message + " at position " + i.ToString(CultureInfo.InvariantCulture) + ".");
            }

            private static bool IsDigit(char c) { return c >= '0' && c <= '9'; }
            private static bool IsWordStart(char c) { return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || c == '_'; }
            private static bool IsWordPart(char c) { return IsWordStart(c) || IsDigit(c); }

            private void SkipWs()
            {
                while (i < s.Length)
                {
                    char c = s[i];
                    if (char.IsWhiteSpace(c)) i++;
                    else if (c == '-' && i + 1 < s.Length && s[i + 1] == '-')
                    {
                        while (i < s.Length && s[i] != '\n') i++;
                    }
                    else break;
                }
            }

            public object Value()
            {
                SkipWs();
                if (i >= s.Length) throw Error("Unexpected end");
                char c = s[i];
                if (c == '{') return Table();
                if (c == '"' || c == '\'') return Text();
                if (c == '-' || IsDigit(c)) return Number();
                if (IsWordStart(c))
                {
                    int start = i;
                    while (i < s.Length && IsWordPart(s[i])) i++;
                    string word = s.Substring(start, i - start);
                    // The script parser's \b also counts non-ASCII letters as word characters.
                    if (i < s.Length && s[i] > '\u007f') throw Error("Unexpected character");
                    if (word == "true") return true;
                    if (word == "false") return false;
                    if (word == "nil") return null;
                    i = start;
                }
                throw Error("Unexpected token");
            }

            private object Number()
            {
                int start = i;
                if (s[i] == '-') i++;
                int digits = i;
                while (i < s.Length && IsDigit(s[i])) i++;
                if (i == digits) throw Error("Unexpected token");
                if (i + 1 < s.Length && s[i] == '.' && IsDigit(s[i + 1]))
                {
                    i++;
                    while (i < s.Length && IsDigit(s[i])) i++;
                }
                if (i < s.Length && (s[i] == 'e' || s[i] == 'E'))
                {
                    int j = i + 1;
                    if (j < s.Length && (s[j] == '+' || s[j] == '-')) j++;
                    if (j < s.Length && IsDigit(s[j]))
                    {
                        i = j;
                        while (i < s.Length && IsDigit(s[i])) i++;
                    }
                }
                // The script parser's \d also takes non-ASCII digits, which then fail to convert.
                if (i < s.Length && char.IsDigit(s[i])) throw Error("Unexpected digit");
                string text = s.Substring(start, i - start);
                long whole;
                if (long.TryParse(text, NumberStyles.Integer, CultureInfo.InvariantCulture, out whole)) return whole;
                return double.Parse(text, NumberStyles.Float | NumberStyles.AllowThousands, CultureInfo.InvariantCulture);
            }

            private string Text()
            {
                char quote = s[i];
                i++;
                int next = s.IndexOfAny(new char[] { quote, '\\' }, i);
                if (next >= 0 && s[next] == quote)
                {
                    string plain = s.Substring(i, next - i);
                    i = next + 1;
                    return plain;
                }
                StringBuilder sb = new StringBuilder();
                while (i < s.Length)
                {
                    char c = s[i];
                    if (c == '\\')
                    {
                        i++;
                        if (i >= s.Length) break;
                        char e = s[i];
                        // The script parser's switch ignores case: \N is a newline there too.
                        switch (e)
                        {
                            case 'n': case 'N': sb.Append('\n'); break;
                            case 't': case 'T': sb.Append('\t'); break;
                            case 'r': case 'R': sb.Append('\r'); break;
                            default:
                                if (char.IsDigit(e))
                                {
                                    int first = i;
                                    while (i < s.Length && char.IsDigit(s[i]) && i - first < 3) i++;
                                    sb.Append((char)int.Parse(s.Substring(first, i - first), NumberStyles.None, CultureInfo.InvariantCulture));
                                    i--;
                                }
                                else sb.Append(e);
                                break;
                        }
                        i++;
                    }
                    else if (c == quote)
                    {
                        i++;
                        return sb.ToString();
                    }
                    else
                    {
                        sb.Append(c);
                        i++;
                    }
                }
                throw Error("Unterminated string");
            }

            private object Table()
            {
                depth++;
                if (depth > 32) throw Error("Nesting exceeds 32 levels");
                i++;
                List<object> positional = new List<object>();
                OrderedDictionary map = new OrderedDictionary(StringComparer.CurrentCultureIgnoreCase);
                Dictionary<int, object> numeric = new Dictionary<int, object>();
                bool hasStringKey = false;
                while (true)
                {
                    SkipWs();
                    if (i >= s.Length) throw Error("Unterminated table");
                    if (s[i] == '}')
                    {
                        i++;
                        break;
                    }
                    object key = null;
                    bool keyed = false;
                    if (s[i] == '[')
                    {
                        i++;
                        key = Value();
                        SkipWs();
                        if (i >= s.Length || s[i] != ']') throw Error("Expected ]");
                        i++;
                        SkipWs();
                        if (i >= s.Length || s[i] != '=') throw Error("Expected =");
                        i++;
                        keyed = true;
                    }
                    else if (IsWordStart(s[i]))
                    {
                        int end = i;
                        while (end < s.Length && IsWordPart(s[end])) end++;
                        int assign = end;
                        while (assign < s.Length && char.IsWhiteSpace(s[assign])) assign++;
                        if (assign < s.Length && s[assign] == '=')
                        {
                            key = s.Substring(i, end - i);
                            i = assign + 1;
                            keyed = true;
                        }
                    }
                    object value = Value();
                    if (!keyed) positional.Add(value);
                    else if (key is long) numeric[checked((int)(long)key)] = value;
                    else if (key is string)
                    {
                        hasStringKey = true;
                        map[(string)key] = value;
                    }
                    // A nil, boolean, fractional or table key is converted differently there.
                    else throw Error("Unsupported table key");
                    SkipWs();
                    if (i < s.Length && (s[i] == ',' || s[i] == ';')) i++;
                }
                depth--;
                List<int> indexes = new List<int>(numeric.Keys);
                indexes.Sort();
                if (!hasStringKey)
                {
                    foreach (int index in indexes)
                    {
                        if (index < 1) throw Error("Unsupported array index");
                        while (positional.Count < index - 1) positional.Add(null);
                        if (positional.Count == index - 1) positional.Add(numeric[index]);
                        else positional[index - 1] = numeric[index];
                    }
                    return positional.ToArray();
                }
                foreach (int index in indexes) map[index.ToString(CultureInfo.InvariantCulture)] = numeric[index];
                for (int n = 0; n < positional.Count; n++) map[(n + 1).ToString(CultureInfo.InvariantCulture)] = positional[n];
                return map;
            }
        }
    }

    // ConvertTo-SortedValue for the reader's own types. It throws wherever the
    // script function could order or merge keys differently, and the caller
    // then uses the script function.
    public static class Canonical
    {
        public static object Sort(object value)
        {
            if (value == null || value is string || value is long || value is int || value is double || value is bool) return value;
            OrderedDictionary map = value as OrderedDictionary;
            if (map != null)
            {
                string[] keys = new string[map.Count];
                int n = 0;
                foreach (object key in map.Keys)
                {
                    if (!(key is string)) throw new InvalidOperationException("Unsupported key type");
                    keys[n++] = (string)key;
                }
                // Sort-Object's default order: current culture, ignoring case.
                Comparison<string> order = delegate(string a, string b)
                {
                    return string.Compare(a, b, CultureInfo.CurrentCulture, CompareOptions.IgnoreCase);
                };
                Array.Sort(keys, order);
                // [ordered]@{} merges keys that differ only in case, and Sort-Object leaves ties unordered.
                OrderedDictionary sorted = new OrderedDictionary(StringComparer.OrdinalIgnoreCase);
                for (n = 0; n < keys.Length; n++)
                {
                    if ((n > 0 && order(keys[n - 1], keys[n]) == 0) || sorted.Contains(keys[n])) throw new InvalidOperationException("Ambiguous key order");
                    sorted.Add(keys[n], Sort(map[keys[n]]));
                }
                return sorted;
            }
            object[] items = value as object[];
            if (items != null)
            {
                object[] copy = new object[items.Length];
                for (int n = 0; n < items.Length; n++) copy[n] = Sort(items[n]);
                return copy;
            }
            throw new InvalidOperationException("Unsupported value type " + value.GetType().FullName);
        }
    }
}
'@
            } catch { Write-Host "Compiled parser unavailable ($($_.Exception.Message)); using the slower script parser." }
        }
        if ("SurvivorUIDiagnostics.LuaData" -as [type]) {
            try { return ,([SurvivorUIDiagnostics.LuaData]::Parse($text, $eq + 1)) }
            catch { Write-Host "Compiled parser stopped: $($_.Exception.GetBaseException().Message) Reading again with the slower script parser." }
        }
    }
    $script:ScalarPattern = [regex]'\G(?:true\b|false\b|nil\b|-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?)'
    $script:FieldPattern = [regex]'\G([A-Za-z_][A-Za-z0-9_]*)\s*='
    $script:Depth = 0
    $script:Src = $text; $script:Pos = $eq + 1
    return ParseValue
}

# ---------- Locate SavedVariables ----------
function Find-SavedVariables {
    # Remembered path first: no recursive scan when it still works.
    if (Test-Path $ConfigPath) {
        try {
            $cfg = Get-Content $ConfigPath -Raw | ConvertFrom-Json
            if ($cfg.SavedVariablesPath -and (Test-Path $cfg.SavedVariablesPath) -and
                (Select-String -Path $cfg.SavedVariablesPath -Pattern "SurvivorUIRebornDiagnostics" -Quiet)) {
                return $cfg.SavedVariablesPath
            }
        } catch {}
    }
    $candidates = @()
    $gameDirs = @("D:\Azeroth Survivors", "C:\Azeroth Survivors", "D:\Games\Azeroth Survivors", "C:\Games\Azeroth Survivors")
    foreach ($gameDir in $gameDirs) {
        $wtf = Join-Path $gameDir "WTF\Account"
        if (Test-Path $wtf) {
            Get-ChildItem -Path $wtf -Recurse -Filter "SurvivorUI.lua" -ErrorAction SilentlyContinue |
                Where-Object { $_.FullName -match 'SavedVariables' } |
                ForEach-Object { $candidates += $_.FullName }
        }
    }
    $roots = @("$env:USERPROFILE", "C:\Games", "D:\Games", "C:\Program Files", "C:\Program Files (x86)")
    foreach ($root in $roots) {
        if (Test-Path $root) {
            Get-ChildItem -Path $root -Recurse -Filter "SurvivorUI.lua" -ErrorAction SilentlyContinue |
                Where-Object { $_.FullName -match 'SavedVariables' } |
                ForEach-Object { $candidates += $_.FullName }
        }
    }
    $valid = @($candidates | Where-Object { (Test-Path $_) -and (Select-String -Path $_ -Pattern "SurvivorUIRebornDiagnostics" -Quiet) })
    if ($valid.Count -eq 1) { return $valid[0] }
    if ($valid.Count -gt 1) {
        Write-Host "Multiple diagnostic files found:"
        for ($i = 0; $i -lt $valid.Count; $i++) { Write-Host "  [$i] $($valid[$i])" }
        $choice = Read-Host "Enter the number to use"
        $idx = 0
        if ([int]::TryParse($choice, [ref]$idx) -and $idx -ge 0 -and $idx -lt $valid.Count) { return $valid[$idx] }
        Fail "Invalid selection."
    }
    Write-Host "Could not find the diagnostic SavedVariables file automatically."
    $picked = Read-Host "Enter your AZ Reborn installation directory, or the full path to SurvivorUI.lua in SavedVariables"
    if (Test-Path $picked -PathType Container) {
        $found = Get-ChildItem -Path $picked -Recurse -Filter "SurvivorUI.lua" -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match 'SavedVariables' } |
            Select-Object -First 1
        if ($found) { return $found.FullName }
        Fail "No SurvivorUI.lua SavedVariables file found under: $picked"
    }
    if (-not (Test-Path $picked)) { Fail "File not found: $picked" }
    return $picked
}

# ---------- Installation manifest ----------
# The launcher keeps its install record at <game root>\.azs\installed.json.
# It describes the installation when the helper runs, which can be newer
# than the build a session was recorded on; the session's own build comes
# from the in-game server handshake (gameBuild).
# Only the game root (the folder holding WTF) is checked, so an unrelated
# .azs folder higher up is never taken for the installation.
function Find-InstallationManifest($savedVariablesPath) {
    if (-not $savedVariablesPath) { return $null }
    $dir = Split-Path -Parent $savedVariablesPath
    while ($dir) {
        $parent = Split-Path -Parent $dir
        if ((Split-Path -Leaf $dir) -eq "WTF") {
            if (-not $parent) { return $null }
            $candidate = Join-Path (Join-Path $parent ".azs") "installed.json"
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
            return $null
        }
        if (-not $parent -or $parent -eq $dir) { break }
        $dir = $parent
    }
    return $null
}

function Read-InstallationManifest($path) {
    if (-not $path) { return [ordered]@{ status = "missing" } }
    try {
        $item = Get-Item -LiteralPath $path
        $json = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        # Arithmetic rather than ToUnixTimeSeconds, which needs .NET 4.6.
        $epoch = New-Object DateTime 1970, 1, 1, 0, 0, 0, ([DateTimeKind]::Utc)
        $modifiedAt = [long][Math]::Floor(($item.LastWriteTimeUtc - $epoch).TotalSeconds)
    } catch {
        return [ordered]@{ status = "unreadable" }
    }
    $version = if ($json -and $json.version -is [string]) { $json.version.Trim() } else { "" }
    $serial = 0L
    if (-not $version -or -not [long]::TryParse([string]$json.serial, [ref]$serial)) { return [ordered]@{ status = "malformed" } }
    return [ordered]@{
        status = "read"; version = $version; serial = $serial
        modifiedAt = $modifiedAt
    }
}

function Get-VersionCore($text) {
    if ($text -and ([string]$text) -match '(\d+(?:\.\d+)+)') { return $Matches[1] }
    return $null
}

# Every distinct runtime-reported build in arrival order: the recorder's list,
# its first observation, then handshake events, which are the only record in
# sessions captured before the list existed.
function Get-ObservedBuilds($session) {
    $builds = New-Object System.Collections.ArrayList
    $candidates = @($session.gameBuilds) + @($session.gameBuild)
    foreach ($event in @($session.events)) {
        if ($event.type -eq "native_hello" -and $event.data) { $candidates += ,$event.data.build }
    }
    foreach ($build in $candidates) {
        if ($null -ne $build -and -not $builds.Contains([string]$build)) { [void]$builds.Add([string]$build) }
    }
    return ,$builds.ToArray()
}

# Associates the upload-time installation with a session only on evidence.
# multiple_builds and different_build rest on the runtime handshake and never
# attribute the serial. same_installation is inferred from the manifest's
# modification time, which is indirect: the launcher does not report it.
# version_match leaves the serial unattributed.
function Get-InstallationEvidence($session, $installation) {
    if ($null -eq $installation) { return $null }
    if ($installation.status -ne "read") { return [ordered]@{ provenance = "upload_time_manifest"; status = $installation.status } }
    $evidence = [ordered]@{
        provenance = "upload_time_manifest"; status = "read"
        version = $installation.version; serial = $installation.serial; manifestModifiedAt = $installation.modifiedAt
    }
    $builds = Get-ObservedBuilds $session
    $sessionVersion = if ($builds.Count -gt 0) { Get-VersionCore $builds[0] }
    $installedVersion = Get-VersionCore $installation.version
    # A later segment starts when its predecessor seals, long after the game
    # started; without the capture start the unchanged-manifest test is unsafe.
    $start = if ($null -ne $session.captureStartedAt) { $session.captureStartedAt } elseif (-not ($session.segment -gt 1)) { $session.startedAt }
    $started = 0.0
    $hasStart = $null -ne $start -and [double]::TryParse([string]$start, [ref]$started)
    if ($builds.Count -gt 1 -or $session.gameBuildChanged) {
        $evidence.association = "multiple_builds"; $evidence.associationBasis = "runtime_handshake"
    } elseif ($sessionVersion -and $sessionVersion -ne $installedVersion) {
        $evidence.association = "different_build"; $evidence.associationBasis = "runtime_handshake"
    } elseif ($hasStart -and $installation.modifiedAt -le $started) {
        $evidence.association = "same_installation"
        $evidence.associationBasis = if ($sessionVersion) { "runtime_handshake+manifest_mtime" } else { "manifest_mtime" }
    } elseif ($sessionVersion) {
        $evidence.association = "version_match"; $evidence.associationBasis = "runtime_handshake"
    } else {
        $evidence.association = "unverified"; $evidence.associationBasis = "none"
    }
    return $evidence
}

# Links a segment to its predecessor from the local SavedVariables first; the
# remote copy is asked only when in-game retention already discarded that part.
function Get-SegmentChain($session) {
    if (-not $session.captureId) { return $null }
    $chain = [ordered]@{ captureId = $session.captureId; segment = $session.segment; previousSegment = $session.previous; status = "first" }
    if ($session.segment -eq 1 -and -not $session.previous) { return $chain }
    $prior = if ($session.previous) { $db.sessions[[string]$session.previous] }
    if (-not $session.previous -or $null -eq $session.seqBase -or -not ($session.segment -gt 1)) {
        $chain.status = "gap"; $chain.reason = "link_missing"
    } elseif ($prior) {
        if ([long]$prior.seqBase + [long]$prior.seq -eq [long]$session.seqBase) { $chain.status = "previous_retained" }
        else { $chain.status = "gap"; $chain.reason = "offset_mismatch" }
    } elseif ($script:VerifiedIndex.ContainsKey([string]$session.previous) -or
        $null -ne (GetRemoteText "$BaseDir/$($session.previous)/manifest.json")) {
        $chain.status = "previous_uploaded"
    } else {
        $chain.status = "gap"; $chain.reason = "previous_missing"
    }
    return $chain
}

# ---------- GitHub upload ----------
$script:GhPath = $null
function Quote-NativeArg($arg) {
    $text = [string]$arg
    if ($text -eq "") { return '""' }
    if ($text -notmatch '[\s"]') { return $text }
    return '"' + ($text -replace '\\', '\\' -replace '"', '\"') + '"'
}
function Invoke-GhNative($arguments) {
    # Windows PowerShell 5.1 can turn native stderr into a terminating
    # NativeCommandError under $ErrorActionPreference="Stop". Run gh
    # as a child process with redirected streams instead, and read
    # the exit code explicitly.
    $outFile = [System.IO.Path]::GetTempFileName()
    $errFile = [System.IO.Path]::GetTempFileName()
    try {
        $argString = ($arguments | ForEach-Object { Quote-NativeArg $_ }) -join " "
        $process = Start-Process -FilePath $script:GhPath -ArgumentList $argString `
            -RedirectStandardOutput $outFile -RedirectStandardError $errFile `
            -Wait -PassThru -NoNewWindow
        $stdout = ""
        $stderr = ""
        if (Test-Path $outFile) { $stdout = Get-Content -Path $outFile -Raw -ErrorAction SilentlyContinue }
        if (Test-Path $errFile) { $stderr = Get-Content -Path $errFile -Raw -ErrorAction SilentlyContinue }
        if ($null -eq $stdout) { $stdout = "" }
        if ($null -eq $stderr) { $stderr = "" }
        return [pscustomobject]@{
            ExitCode = $process.ExitCode
            StdOut = $stdout
            StdErr = $stderr
        }
    } finally {
        Remove-Item $outFile -Force -ErrorAction SilentlyContinue
        Remove-Item $errFile -Force -ErrorAction SilentlyContinue
    }
}
function GhApiResult($method, $path, $bodyObj) {
    $ghArgs = @("api", "--method", $method, $path)
    $tmp = $null
    try {
        if ($null -ne $bodyObj) {
            $tmp = [System.IO.Path]::GetTempFileName()
            WriteExactText $tmp ($bodyObj | ConvertTo-Json -Depth 10 -Compress)
            $ghArgs += @("--input", $tmp)
        }
        $network = [Diagnostics.Stopwatch]::StartNew()
        try { $result = Invoke-GhNative $ghArgs }
        finally {
            $script:NetworkCalls++
            $script:NetworkMillis += $network.ElapsedMilliseconds
        }
        if ($result.ExitCode -eq 0) {
            $data = $true
            if ($result.StdOut -and $result.StdOut.Trim() -ne "") {
                $data = $result.StdOut | ConvertFrom-Json
            }
            return [pscustomobject]@{
                Ok = $true; IsNotFound = $false; StatusCode = 200
                ExitCode = 0; Data = $data; Error = ""
            }
        }
        $combined = ($result.StdErr + "`n" + $result.StdOut).Trim()
        $statusCode = $null
        if ($combined -match 'HTTP\s+(\d{3})') { $statusCode = [int]$Matches[1] }
        return [pscustomobject]@{
            Ok = $false; IsNotFound = ($statusCode -eq 404); StatusCode = $statusCode
            ExitCode = $result.ExitCode; Data = $null; Error = $combined
        }
    } finally {
        if ($tmp -and (Test-Path $tmp)) { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
    }
}
function GhApi($method, $path, $bodyObj) {
    $result = GhApiResult $method $path $bodyObj
    if ($result.Ok) { return $result.Data }
    if ($result.IsNotFound) { return $null }
    $detail = $result.Error
    if (-not $detail) { $detail = "no error output from gh" }
    throw "GitHub API $method $path failed (exit $($result.ExitCode)): $detail"
}
function Sha256Hex($text) {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
    $hash = [System.Security.Cryptography.SHA256]::Create()
    try { return [System.BitConverter]::ToString($hash.ComputeHash($bytes)).Replace("-", "").ToLowerInvariant() }
    finally { $hash.Dispose() }
}
function GitBlobId($text) {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
    $header = [System.Text.Encoding]::ASCII.GetBytes("blob $($bytes.Length)`0")
    $hash = [System.Security.Cryptography.SHA1]::Create()
    try {
        [void]$hash.TransformBlock($header, 0, $header.Length, $header, 0)
        [void]$hash.TransformFinalBlock($bytes, 0, $bytes.Length)
        return [System.BitConverter]::ToString($hash.Hash).Replace("-", "").ToLowerInvariant()
    } finally { $hash.Dispose() }
}
# One recursive tree read at the start replaces a directory listing per verified
# session and a 404 per missing file: 207 calls for eight new sessions before.
$script:RemoteHead = $null
$script:RemoteBlobs = $null
$script:Staged = [ordered]@{}
function Initialize-RemoteTree($branch) {
    $head = GhApi "GET" "repos/$Repo/branches/$branch"
    $commit = $head.commit.sha
    $treeSha = $head.commit.commit.tree.sha
    if (-not ($commit -and $treeSha)) { return }
    $tree = GhApi "GET" "repos/$Repo/git/trees/$($treeSha)?recursive=1"
    # A truncated listing (over 100,000 entries) cannot prove a file absent:
    # keep the per-file Contents API path then.
    if (-not $tree -or $tree.truncated) { return }
    $blobs = @{}
    foreach ($entry in @($tree.tree)) {
        if ($entry.type -eq "blob") { $blobs[[string]$entry.path] = [string]$entry.sha }
    }
    $script:RemoteHead = [pscustomobject]@{ Branch = $branch; Commit = [string]$commit; Tree = [string]$treeSha }
    $script:RemoteBlobs = $blobs
}
function Test-VerifiedDirectory($base, $expected) {
    $blobs = @{}
    if ($script:RemoteBlobs) {
        $prefix = "$base/"
        foreach ($path in $script:RemoteBlobs.Keys) {
            if (-not $path.StartsWith($prefix)) { continue }
            $name = $path.Substring($prefix.Length)
            if ($name -notmatch '/') { $blobs[$name] = $script:RemoteBlobs[$path] }
        }
    } else {
        $rows = @(GhApi "GET" "repos/$Repo/contents/$base")
        foreach ($row in $rows) {
            if ($row.type -eq "file") { $blobs[$row.name] = $row.sha }
        }
    }
    if ($null -eq $expected.manifest -or $expected.manifest -ne $blobs["manifest.json"]) { return $false }
    foreach ($file in $expected.files.PSObject.Properties) {
        if ($blobs[$file.Name] -ne $file.Value) { return $false }
    }
    return $true
}
function WriteExactText($path, $contentText) {
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($path, $contentText, $utf8NoBom)
}
function Save-VerifiedIndex($path, $entries) {
    $temp = "$path.$PID.tmp"
    WriteExactText $temp (@{ repository = $Repo; version = 1; sessions = $entries } | ConvertTo-Json -Depth 10 -Compress)
    # PowerShell passes $null to a .NET string parameter as "", which Replace
    # rejects; that kept every index after the first from being saved.
    if (Test-Path -LiteralPath $path) { [IO.File]::Replace($temp, $path, [NullString]::Value) }
    else { [IO.File]::Move($temp, $path) }
}
# Replay reads every events-*.json in the folder, so chunks left by an
# earlier export with other boundaries must not survive next to these.
function Write-LocalExport($exportDir, $texts) {
    New-Item -ItemType Directory -Force -Path $exportDir | Out-Null
    foreach ($stale in @(Get-ChildItem -LiteralPath $exportDir -Filter "events-*.json" -File)) {
        if (-not $texts.Contains($stale.Name)) { Remove-Item -LiteralPath $stale.FullName -Force }
    }
    foreach ($name in $texts.Keys) { WriteExactText (Join-Path $exportDir $name) $texts[$name] }
}
function Read-RemoteBlob($sha) {
    $blob = GhApi "GET" "repos/$Repo/git/blobs/$sha"
    if ($blob -and $blob.content) {
        return [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($blob.content -replace '\s', '')))
    }
    return $null
}
function GetRemoteText($path) {
    if ($script:Staged.Contains($path)) { return $script:Staged[$path] }
    if ($script:RemoteBlobs) {
        if (-not $script:RemoteBlobs.ContainsKey($path)) { return $null }
        return Read-RemoteBlob $script:RemoteBlobs[$path]
    }
    $res = GhApi "GET" "repos/$Repo/contents/$path"
    if ($null -eq $res) { return $null }
    if ($res.content) {
        return [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($res.content -replace '\s', '')))
    }
    # The Contents API returns empty content for files over 1 MB;
    # fetch the same file through the Git Blob API instead.
    if ($res.sha) { return Read-RemoteBlob $res.sha }
    return $null
}
function PutFile($path, $contentText, $message) {
    if ($script:RemoteBlobs) {
        # Staged for the one commit Publish-Staged makes; identical content creates none.
        if ($script:RemoteBlobs[$path] -ne (GitBlobId $contentText)) { $script:Staged[$path] = $contentText }
        return
    }
    $existingText = GetRemoteText $path
    if ($null -ne $existingText -and (Sha256Hex $existingText) -eq (Sha256Hex $contentText)) {
        return # identical: no unnecessary commit
    }
    $b64 = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($contentText))
    $existing = GhApi "GET" "repos/$Repo/contents/$path"
    $body = @{ message = $message; content = $b64 }
    if ($existing -and $existing.sha) { $body.sha = $existing.sha }
    $res = GhApi "PUT" "repos/$Repo/contents/$path" $body
    if ($null -eq $res) { throw "Upload failed for $path. Check your connection and run the script again." }
}
# A written file reads back at once on the Contents API path; staged files are
# checked by Publish-Staged against the committed tree.
function Confirm-RemoteFile($path, $contentText) {
    if ($script:RemoteBlobs) { return }
    $remoteText = GetRemoteText $path
    if ($null -eq $remoteText -or (Sha256Hex $remoteText) -ne (Sha256Hex $contentText)) {
        throw "Verification failed for $path. Run the script again to retry."
    }
}
# Every staged file in one commit: a tree per 8 MB of content (each on the one
# before), the commit, and a fast-forward of the branch, which fails rather than
# overwrite a commit pushed since the start. The committed tree's blob ids must
# then equal those of the local texts.
function Publish-Staged($message) {
    if ($script:Staged.Count -eq 0) { return }
    $tree = $script:RemoteHead.Tree
    $entries = @()
    $size = 0
    $paths = @($script:Staged.Keys)
    for ($i = 0; $i -lt $paths.Count; $i++) {
        $text = $script:Staged[$paths[$i]]
        $entries += ,@{ path = $paths[$i]; mode = "100644"; type = "blob"; content = $text }
        $size += $text.Length
        if ($size -ge 8388608 -or $i -eq $paths.Count - 1) {
            $created = GhApi "POST" "repos/$Repo/git/trees" @{ base_tree = $tree; tree = $entries }
            if (-not ($created -and $created.sha)) { throw "Creating the upload tree failed. Run the script again." }
            $tree = $created.sha
            $entries = @()
            $size = 0
        }
    }
    $commit = GhApi "POST" "repos/$Repo/git/commits" @{ message = $message; tree = $tree; parents = @($script:RemoteHead.Commit) }
    if (-not ($commit -and $commit.sha)) { throw "Creating the upload commit failed. Run the script again." }
    $moved = GhApiResult "PATCH" "repos/$Repo/git/refs/heads/$($script:RemoteHead.Branch)" @{ sha = $commit.sha; force = $false }
    if (-not $moved.Ok) { throw "The repository changed during the upload. Run the script again. $($moved.Error)" }
    $committed = GhApi "GET" "repos/$Repo/git/trees/$($tree)?recursive=1"
    $blobs = @{}
    foreach ($entry in @($committed.tree)) { if ($entry.type -eq "blob") { $blobs[[string]$entry.path] = [string]$entry.sha } }
    foreach ($path in $paths) {
        if ($blobs[$path] -ne (GitBlobId $script:Staged[$path])) { throw "Verification failed for $path. Run the script again to retry." }
    }
    $script:RemoteHead = [pscustomobject]@{ Branch = $script:RemoteHead.Branch; Commit = [string]$commit.sha; Tree = [string]$tree }
    foreach ($path in $paths) { $script:RemoteBlobs[$path] = $blobs[$path] }
    $script:Staged.Clear()
}

# Sorting a 3,000-event session value by value in script took about five
# seconds on Windows PowerShell 5.1, on every run for every stored session.
function ConvertTo-SortedValue($value, [switch]$ScriptOnly) {
    if ($null -eq $value) { return $null }
    if (-not $ScriptOnly -and ("SurvivorUIDiagnostics.Canonical" -as [type])) {
        try { return ,([SurvivorUIDiagnostics.Canonical]::Sort($value)) } catch { }
    }
    if ($value -is [System.Collections.IDictionary]) {
        $sorted = [ordered]@{}
        foreach ($key in @($value.Keys | Sort-Object)) {
            $sorted[[string]$key] = ConvertTo-SortedValue $value[$key] -ScriptOnly
        }
        return $sorted
    }
    if ($value -is [pscustomobject]) {
        $sorted = [ordered]@{}
        foreach ($prop in @($value.PSObject.Properties | Sort-Object Name)) {
            $sorted[$prop.Name] = ConvertTo-SortedValue $prop.Value -ScriptOnly
        }
        return $sorted
    }
    if ($value -is [System.Collections.IEnumerable] -and $value -isnot [string]) {
        $items = @()
        foreach ($item in $value) { $items += ,(ConvertTo-SortedValue $item -ScriptOnly) }
        return ,$items
    }
    return $value
}
function New-EventChunks($events, $maxBytes) {
    $chunks = @()
    $current = New-Object System.Collections.Generic.List[string]
    $currentBytes = 2
    foreach ($event in $events) {
        $json = ConvertTo-SortedValue $event | ConvertTo-Json -Depth 30 -Compress
        $bytes = [System.Text.Encoding]::UTF8.GetByteCount($json)
        $extra = $bytes
        if ($current.Count -gt 0) { $extra += 1 }
        if ($current.Count -gt 0 -and ($currentBytes + $extra) -gt $maxBytes) {
            $chunks += ,("[" + ($current -join ",") + "]")
            $current.Clear()
            $currentBytes = 2
            $extra = $bytes
        }
        $current.Add($json)
        $currentBytes += $extra
    }
    if ($current.Count -gt 0 -or $chunks.Count -eq 0) {
        $chunks += ,("[" + ($current -join ",") + "]")
    }
    return ,$chunks
}

# ---------- Main ----------
$BaseDir = "sessions"
if ($SelfTest) { $BaseDir = "test" }
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { Fail "GitHub CLI (gh) was not found. Install it and run: gh auth login" }
$script:GhPath = (Get-Command gh).Source
$auth = Invoke-GhNative @("auth", "status")
if ($auth.ExitCode -ne 0) {
    $detail = ($auth.StdErr + "`n" + $auth.StdOut).Trim()
    Fail "GitHub CLI is not authenticated. Run: gh auth login. $detail"
}
try {
    $repoInfo = GhApi "GET" "repos/$Repo"
} catch {
    Fail $_.Exception.Message
}
if ($null -eq $repoInfo) { Fail "Repository $Repo was not found or is not accessible." }
if (-not $repoInfo.private) { Fail "Repository $Repo is public. Refusing to upload diagnostics to a public repository." }
try { Initialize-RemoteTree $repoInfo.default_branch } catch { $script:RemoteBlobs = $null }

$svPath = $null
if ($SelfTest) {
    $svPath = Join-Path $ScriptDir "selftest-SavedVariables.lua"
    $fixture = @'
SurvivorUIRebornDiagnostics = {
    ["schema"] = 1,
    ["order"] = { [1] = "selftest-001" },
    ["sessions"] = {
        ["selftest-001"] = {
            ["id"] = "selftest-001", ["schema"] = 1, ["status"] = "completed",
            ["addonCommit"] = "selftest", ["startedAt"] = 1, ["endedAt"] = 2,
            ["events"] = {
                [1] = { ["seq"] = 1, ["type"] = "abilities_update", ["data"] = { ["name"] = "神圣战马", ["rank"] = 3 } },
                [2] = { ["seq"] = 2, ["type"] = "curse_banner", ["data"] = { ["text"] = "Проклятие тяготеет над тобой: орда накатывает волной (20 с)!" } },
                [3] = { ["seq"] = 3, ["type"] = "jewelry_update", ["data"] = { ["items"] = { [1] = { ["name"] = "埃库利亚指环", ["rank"] = 68 } } } },
                [4] = { ["seq"] = 4, ["type"] = "tooltip", ["data"] = { ["lines"] = { [1] = "Upgrades: +10% damage" } } },
            },
        },
    },
}
'@
    Set-Content -Path $svPath -Value $fixture -Encoding UTF8
} else {
    $svPath = Find-SavedVariables
    @{ SavedVariablesPath = $svPath } | ConvertTo-Json | Set-Content -Path $ConfigPath -Encoding UTF8
    $script:Installation = Read-InstallationManifest (Find-InstallationManifest $svPath)
    if ($script:Installation.status -eq "read") {
        Write-Host "Installation manifest (read now, not reported by the game): $($script:Installation.version), serial $($script:Installation.serial)"
    } else {
        Write-Host "Installation manifest $($script:Installation.status); continuing without an installation serial."
    }
}
if ((Get-Item $svPath).Length -gt 67108864) { Fail "SavedVariables file exceeds the 64 MB parser limit." }
$text = Get-Content $svPath -Raw -Encoding UTF8
$parseTimer = [Diagnostics.Stopwatch]::StartNew()
$db = ParseDiagnostics $text
Write-Host "Parsed SavedVariables in $($parseTimer.ElapsedMilliseconds) ms"
if (-not $db.sessions -or -not $db.order -or $db.order.Count -eq 0) { Fail "No diagnostic sessions found. In game, run /sui reborn record start, play, then /sui reborn record stop." }
if ($db.droppedSessions) { Write-Host "In-game retention has discarded $($db.droppedSessions) older sessions or segments in total (ten are kept); discarded parts are not in this file." }

$eligible = @()
foreach ($id in $db.order) {
    $s = $db.sessions[$id]
    if ($s.status -eq "active") {
        $eligible += ,@{ Id = $id; RecoveredActive = $true }
    } elseif ($s.status -eq "completed" -or $s.status -eq "truncated" -or $s.status -eq "interrupted") {
        $eligible += ,@{ Id = $id; RecoveredActive = $false }
    }
}
if ($eligible.Count -eq 0) { Fail "No completed or recoverable session found. Stop recording in game first (/sui reborn record stop)." }

$indexPath = Join-Path $ScriptDir "verified-uploads.json"
if (-not $SelfTest -and (Test-Path -LiteralPath $indexPath)) {
    try {
        $prior = Get-Content -LiteralPath $indexPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($prior.repository -eq $Repo -and $prior.version -eq 1) {
            foreach ($entry in $prior.sessions.PSObject.Properties) { $script:VerifiedIndex[$entry.Name] = $entry.Value }
        }
    } catch { Write-Host "Verification index unavailable; checking full remote contents." }
}

if ($SelfTest) {
    $session = $db.sessions["selftest-001"]
    $events = @($session.events)
    function AssertSelfTest($condition, $message) {
        if (-not $condition) { Fail "SELF-TEST FAIL: $message" }
    }
    AssertSelfTest ($db.order.Count -eq 1) "order must be a single-element array"
    AssertSelfTest ($db.order[0] -eq "selftest-001") "order[0] must be selftest-001"
    AssertSelfTest ($events.Count -eq 4) "event count must be 4"
    AssertSelfTest ($events[0].seq -eq 1 -and $events[0].type -eq "abilities_update") "event 1 order/type mismatch"
    AssertSelfTest ($events[1].seq -eq 2 -and $events[1].type -eq "curse_banner") "event 2 order/type mismatch"
    AssertSelfTest ($events[2].seq -eq 3 -and $events[2].type -eq "jewelry_update") "event 3 order/type mismatch"
    AssertSelfTest ($events[3].seq -eq 4 -and $events[3].type -eq "tooltip") "event 4 order/type mismatch"
    AssertSelfTest ($events[0].data["name"] -eq "神圣战马") "Chinese ability name was not preserved"
    AssertSelfTest ($events[1].data["text"] -like "*Проклятие*") "Russian curse text was not preserved"
    AssertSelfTest ($events[2].data["items"].Count -eq 1) "jewelry items must remain a single-element array"
    AssertSelfTest ($events[2].data["items"][0]["name"] -eq "埃库利亚指环") "Chinese jewelry name was not preserved"
    AssertSelfTest ($events[3].data["lines"].Count -eq 1) "tooltip lines must remain a single-element array"
    AssertSelfTest ($events[3].data["lines"][0] -eq "Upgrades: +10% damage") "tooltip line was not preserved"
    $bigPayload = "x" * 12000
    $bigEvents = @()
    for ($i = 1; $i -le 200; $i++) {
        $bigEvents += ,@{ seq = $i; type = "synthetic"; data = @{ text = $bigPayload } }
    }
    $bigChunks = New-EventChunks $bigEvents 524288
    AssertSelfTest ($bigChunks.Count -gt 1) "payload over 1 MB must produce multiple chunks"
    $bigParsed = @()
    foreach ($chunk in $bigChunks) {
        AssertSelfTest ([System.Text.Encoding]::UTF8.GetByteCount($chunk) -le 524288) "chunk must not exceed 512 KiB"
        $decoded = ConvertFrom-Json -InputObject $chunk
        $bigParsed += @($decoded)
    }
    AssertSelfTest ($bigParsed.Count -eq 200) "all synthetic events must survive chunking"
}

function Format-ProvenanceSummary($meta) {
    $lines = ""
    if ($meta.gameBuildChanged) {
        $lines += "- Game builds (runtime-reported, server handshake): $(@($meta.gameBuilds) -join ', '); the build changed during the session, so no single build applies`n"
    } elseif ($null -ne $meta.gameBuild) {
        $lines += "- Game build (runtime-reported, server handshake): $($meta.gameBuild)`n"
    }
    $installation = $meta.installation
    if ($installation -and $installation.status -eq "read") {
        $basis = switch ($installation.associationBasis) {
            "runtime_handshake" { "runtime-reported build compared with the manifest version" }
            "manifest_mtime" { "inferred from the manifest modification time; no runtime build" }
            "runtime_handshake+manifest_mtime" { "runtime-reported version matches; unchanged installation inferred from the manifest modification time" }
            "none" { "no evidence ties the installation to this session" }
            default { "basis not recorded by the helper that first uploaded this session" }
        }
        $lines += "- Installation manifest at upload: $($installation.version), serial $($installation.serial)`n"
        $lines += "- Installation association: $($installation.association) ($basis)`n"
    } elseif ($installation -and $installation.status -eq "original_unavailable") {
        $lines += "- Installation at original upload: unavailable (original metadata $($installation.reason)); not re-derived from the current installation`n"
    } elseif ($installation) {
        $lines += "- Installation manifest at upload: $($installation.status)`n"
    }
    $chain = $meta.segmentChain
    if ($chain) {
        $part = "- Segment $($chain.segment) of capture $($chain.captureId)"
        $lines += switch ($chain.status) {
            "first" { "$part (first part)`n" }
            "previous_retained" { "$part; previous part $($chain.previousSegment) retained with continuous offsets`n" }
            "previous_uploaded" { "$part; previous part $($chain.previousSegment) no longer retained in game, already uploaded`n" }
            default { "$part; GAP ($($chain.reason)) before this part: the capture is incomplete`n" }
        }
    }
    return $lines
}

# A finished session as the game keeps it, without rebuilding its export: the game
# never changes a completed session again, only drops it from retention.
function Get-SessionKey($session) {
    $events = @($session.events)
    $last = if ($events.Count -gt 0) { $events[$events.Count - 1].seq } else { "" }
    return "$($session.schema)|$($session.status)|$($session.startedAt)|$($session.endedAt)|$($events.Count)|$last|" +
        "$([bool]$session.truncated)|$($session.addonCommit)|$($session.captureId)|$($session.segment)|$($session.seqBase)"
}
# The local export mirrors the verified remote copy. Regenerating it here would
# pair the original upload with the current installation.
function Complete-VerifiedSession($base, $known, $exportDir) {
    $expected = @{ "manifest.json" = $known.manifest }
    foreach ($file in $known.files.PSObject.Properties) { $expected[$file.Name] = $file.Value }
    $coherent = @(Get-ChildItem -LiteralPath $exportDir -Filter "events-*.json" -File -ErrorAction SilentlyContinue |
        Where-Object { -not $expected.ContainsKey($_.Name) }).Count -eq 0
    foreach ($name in $expected.Keys) {
        if (-not $coherent) { break }
        $path = Join-Path $exportDir $name
        $coherent = (Test-Path -LiteralPath $path -PathType Leaf) -and (GitBlobId ([IO.File]::ReadAllText($path))) -eq $expected[$name]
    }
    if ($coherent) { return }
    $texts = @{}
    foreach ($name in $expected.Keys) {
        $texts[$name] = GetRemoteText "$base/$name"
        if ($null -eq $texts[$name] -or (GitBlobId $texts[$name]) -ne $expected[$name]) {
            throw "Remote copy of $base/$name changed during verification. Run the script again."
        }
    }
    Write-LocalExport $exportDir $texts
}
function Process-DiagnosticSession($sessionId, $recoveredActive) {
    if ($sessionId -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') { throw "Session ID '$sessionId' contains unsafe characters; refusing to use it in paths." }
    $session = $db.sessions[$sessionId]
    $exportDir = Join-Path $ScriptDir ("export\" + $sessionId)
    $base = "$BaseDir/$sessionId"
    $key = Get-SessionKey $session
    $known = $script:VerifiedIndex[$sessionId]
    # Rebuilding and hashing an unchanged session's export took most of a run
    # spent on the ten retained sessions; its remote blob ids still decide.
    if (-not $SelfTest -and -not $recoveredActive -and $session.status -eq "completed" -and $known -and $known.key -eq $key -and
        $null -ne $known.runCount -and (Test-VerifiedDirectory $base $known)) {
        Complete-VerifiedSession $base $known $exportDir
        return [pscustomobject]@{
            SessionId = $sessionId; Status = "verified"; StartedAt = $session.startedAt; EventCount = @($session.events).Count
            RunCount = $known.runCount; AddonCommit = $session.addonCommit; Path = $base; Chain = $null
        }
    }
    $prepareTimer = [Diagnostics.Stopwatch]::StartNew()
    $events = @($session.events)
    $runs = @($events | ForEach-Object { $_.run } | Where-Object { $_ } | Select-Object -Unique).Count

    $exportStatus = $session.status
    if ($recoveredActive) { $exportStatus = "recovered" }
    $meta = [ordered]@{
        sessionId = $sessionId; schema = $session.schema; status = $exportStatus
        originalStatus = $session.status; recovered = [bool]$recoveredActive; incomplete = [bool]$recoveredActive
        addonVersion = $session.addonVersion; addonCommit = $session.addonCommit
        gameLanguage = $session.gameLanguage; class = $session.class
        startedAt = $session.startedAt; endedAt = $session.endedAt
        truncated = [bool]$session.truncated; eventCount = $events.Count; runCount = $runs
    }
    if ($session.dropped -is [System.Collections.IDictionary] -and $session.dropped.Count -gt 0) {
        $meta.dropped = ConvertTo-SortedValue $session.dropped
    }
    $builds = Get-ObservedBuilds $session
    if ($builds.Count -eq 1 -and -not $session.gameBuildChanged) {
        $meta.gameBuild = $builds[0]
        $meta.gameProto = $session.gameProto
    } elseif ($builds.Count -gt 0 -or $session.gameBuildChanged) {
        $meta.gameBuilds = $builds
        $meta.gameBuildChanged = $true
    }
    if ($null -ne $session.interfaceProto) { $meta.interfaceProto = $session.interfaceProto }
    if ($session.captureId) {
        $meta.captureId = $session.captureId
        $meta.segment = $session.segment
        $meta.seqBase = $session.seqBase
        $meta.previousSegment = $session.previous
        if ($null -ne $session.captureStartedAt) { $meta.captureStartedAt = $session.captureStartedAt }
    }
    $sessionMeta = $meta | ConvertTo-Json -Depth 10 -Compress
    $chunks = New-EventChunks $events 524288
    # The session's own content, without upload-time installation or retention
    # state: a game update or an in-game eviction must not send every verified
    # session back to a full check.
    $fingerprint = Sha256Hex ($sessionMeta + "`n" + ($chunks -join "`n"))

    $result = [pscustomobject]@{
        SessionId = $sessionId; Status = "uploaded"; StartedAt = $session.startedAt
        EventCount = $events.Count; RunCount = $runs; AddonCommit = $session.addonCommit; Path = $base; Chain = $null
    }
    Write-Host "$sessionId prepared and hashed in $($prepareTimer.ElapsedMilliseconds) ms; checking GitHub..."
    if (-not $SelfTest -and $known -and $known.fingerprint -eq $fingerprint -and (Test-VerifiedDirectory $base $known)) {
        Complete-VerifiedSession $base $known $exportDir
        $script:VerifiedIndex[$sessionId] = [pscustomobject]@{
            fingerprint = $fingerprint; manifest = $known.manifest; files = $known.files; key = $key; runCount = $runs
        }
        $result.Status = "verified"
        return $result
    }

    $remoteManifest = $null
    $remoteManifestText = GetRemoteText "$base/manifest.json"
    if ($null -ne $remoteManifestText) {
        $remoteManifest = $remoteManifestText | ConvertFrom-Json
        $remoteComplete = $true
        $remoteEvents = @()
        $remoteTexts = [ordered]@{}
        foreach ($name in @($remoteManifest.files.PSObject.Properties.Name | Sort-Object)) {
            $remoteText = GetRemoteText "$base/$name"
            if ($null -eq $remoteText -or (Sha256Hex $remoteText) -ne $remoteManifest.files.$name) {
                $remoteComplete = $false
                break
            }
            if ($name -like "events-*.json") {
                $decoded = ConvertFrom-Json -InputObject $remoteText
                $remoteEvents += @($decoded)
            }
            $remoteTexts[$name] = $remoteText
        }
        if ($remoteComplete) {
            for ($i = 0; $i -lt $remoteEvents.Count; $i++) {
                if ($remoteEvents[$i].seq -ne ($i + 1)) { $remoteComplete = $false; break }
            }
        }
        if ($remoteComplete) {
            $remoteCanonical = ConvertTo-SortedValue ([object[]]@($remoteEvents)) | ConvertTo-Json -Depth 30 -Compress
            $localCanonical = ConvertTo-SortedValue ([object[]]@($events)) | ConvertTo-Json -Depth 30 -Compress
            if ($remoteCanonical -ne $localCanonical) {
                throw "Session $sessionId already exists remotely with different contents. Refusing to overwrite; investigate the collision."
            }
            $verifiedBlobs = @{}
            foreach ($name in $remoteTexts.Keys) { $verifiedBlobs[$name] = GitBlobId $remoteTexts[$name] }
            $remoteTexts["manifest.json"] = $remoteManifestText
            Write-LocalExport $exportDir $remoteTexts
            $script:VerifiedIndex[$sessionId] = [pscustomobject]@{
                fingerprint = $fingerprint; manifest = (GitBlobId $remoteManifestText); files = [pscustomobject]$verifiedBlobs
                key = $key; runCount = $runs
            }
            $result.Status = "verified"
            return $result
        }
        $result.Status = "recovered"
    }

    $result.Chain = Get-SegmentChain $session
    if ($result.Chain) { $meta.segmentChain = $result.Chain }
    $installation = Get-InstallationEvidence $session $script:Installation
    if ($installation) { $meta.installation = $installation }
    # A repair keeps the metadata and summary the session was first uploaded
    # with: the remote copy, else the local export copy, when either still
    # matches the remote manifest. Lost original metadata is marked
    # unavailable instead of being replaced by the current installation.
    $kept = @{}
    if ($remoteManifest) {
        $lostReason = "not_listed"
        foreach ($name in @("metadata.json", "summary.md")) {
            $expected = $remoteManifest.files.$name
            if (-not $expected) { continue }
            $candidate = GetRemoteText "$base/$name"
            if ($name -eq "metadata.json") { $lostReason = if ($null -eq $candidate) { "missing" } else { "corrupted" } }
            $localPath = Join-Path $exportDir $name
            if (($null -eq $candidate -or (Sha256Hex $candidate) -ne $expected) -and (Test-Path -LiteralPath $localPath -PathType Leaf)) {
                $candidate = [IO.File]::ReadAllText($localPath)
            }
            if ($null -ne $candidate -and (Sha256Hex $candidate) -eq $expected) { $kept[$name] = $candidate }
        }
        if (-not $kept.ContainsKey("metadata.json")) {
            $meta.installation = [ordered]@{ provenance = "upload_time_manifest"; status = "original_unavailable"; reason = $lostReason }
        }
    }
    $summaryMeta = $meta
    $files = [ordered]@{}
    if ($kept.ContainsKey("metadata.json")) {
        $files["metadata.json"] = $kept["metadata.json"]
        $summaryMeta = $kept["metadata.json"] | ConvertFrom-Json
    } else {
        $files["metadata.json"] = $meta | ConvertTo-Json -Depth 10 -Compress
    }
    for ($i = 0; $i -lt $chunks.Count; $i++) {
        $files[("events-{0:D3}.json" -f ($i + 1))] = $chunks[$i]
    }
    $files["summary.md"] = if ($kept.ContainsKey("summary.md")) { $kept["summary.md"] } else {
        "# Diagnostic session $sessionId`n`n- Status: $exportStatus`n- Original status: $($session.status)`n- Recovered active session: $([bool]$recoveredActive)`n- Addon commit: $($session.addonCommit)`n$(Format-ProvenanceSummary $summaryMeta)- Events: $($events.Count)`n- Runs: $runs`n- Truncated: $($session.truncated)`n"
    }
    $manifest = [ordered]@{ sessionId = $sessionId; files = [ordered]@{} }
    foreach ($name in $files.Keys) {
        $manifest.files[$name] = Sha256Hex $files[$name]
    }
    $files["manifest.json"] = $manifest | ConvertTo-Json -Depth 10 -Compress
    Write-LocalExport $exportDir $files

    foreach ($name in $files.Keys) {
        if ($name -ne "manifest.json") { PutFile "$base/$name" $files[$name] "diagnostics: $sessionId $name" }
    }
    foreach ($name in $manifest.files.Keys) { Confirm-RemoteFile "$base/$name" $files[$name] }
    # Manifest last: on the Contents API path, publish it only after every data
    # file verified. A staged upload lands in one commit.
    PutFile "$base/manifest.json" $files["manifest.json"] "diagnostics: $sessionId manifest"
    Confirm-RemoteFile "$base/manifest.json" $files["manifest.json"]
    $verifiedBlobs = @{}
    foreach ($name in $manifest.files.Keys) { $verifiedBlobs[$name] = GitBlobId $files[$name] }
    $script:VerifiedIndex[$sessionId] = [pscustomobject]@{
        fingerprint = $fingerprint; manifest = (GitBlobId $files["manifest.json"]); files = [pscustomobject]$verifiedBlobs
        key = $key; runCount = $runs
    }
    return $result
}

$uploaded = @()
$recovered = @()
$skipped = @()
$failed = @()
$verified = @()
$existingLatest = $null
if (-not $SelfTest) {
    $existingLatestText = GetRemoteText "latest.json"
    if ($null -ne $existingLatestText) {
        try { $existingLatest = $existingLatestText | ConvertFrom-Json } catch {}
    }
}
foreach ($entry in $eligible) {
    try {
        $r = Process-DiagnosticSession $entry.Id $entry.RecoveredActive
        if ($r.Status -eq "verified") {
            $skipped += ,$r
        } elseif ($r.Status -eq "recovered") {
            if ($existingLatest -and $existingLatest.sessionId -eq $r.SessionId) {
                $skipped += ,$r
            } else {
                $recovered += ,$r
            }
        } else {
            $uploaded += ,$r
        }
        $verified += ,$r
        Write-Host "$($r.Status): $($r.SessionId) ($($r.EventCount) events, $($r.RunCount) runs)"
        if ($r.Chain -and $r.Chain.status -eq "gap") {
            Write-Host "warning: $($r.SessionId) follows a missing part of capture $($r.Chain.captureId) ($($r.Chain.reason)); the capture is incomplete." -ForegroundColor Yellow
        }
    } catch {
        $failed += ,$entry.Id
        Write-Host "failed: $($entry.Id): $($_.Exception.Message)" -ForegroundColor Red
    }
}

if (-not $SelfTest -and $verified.Count -gt 0) {
    $newest = $verified | Sort-Object StartedAt | Select-Object -Last 1
    $updateLatest = $true
    if ($existingLatest -and $existingLatest.startedAt -and $newest.StartedAt -and [double]$existingLatest.startedAt -gt [double]$newest.StartedAt) {
        $updateLatest = $false
    }
    if ($updateLatest) {
        $latest = [ordered]@{ sessionId = $newest.SessionId; path = $newest.Path; addonCommit = $newest.AddonCommit; eventCount = $newest.EventCount; runCount = $newest.RunCount; startedAt = $newest.StartedAt }
        PutFile "latest.json" ($latest | ConvertTo-Json -Depth 10 -Compress) "diagnostics: latest $($newest.SessionId)"
    }
}

if ($script:Staged.Count -gt 0) {
    $sent = @($verified | Where-Object { $path = "$($_.Path)/"; @($script:Staged.Keys | Where-Object { $_.StartsWith($path) }).Count -gt 0 })
    $names = @($sent | ForEach-Object { $_.SessionId })
    $message = if ($names.Count -gt 0) { "diagnostics: $($names -join ', ')" } else { "diagnostics: latest" }
    try {
        Publish-Staged $message
    } catch {
        Write-Host "failed: upload commit: $($_.Exception.Message)" -ForegroundColor Red
        foreach ($r in $sent) {
            $script:VerifiedIndex.Remove($r.SessionId)
            $failed += ,$r.SessionId
        }
        $uploaded = @($uploaded | Where-Object { $names -notcontains $_.SessionId })
        $recovered = @($recovered | Where-Object { $names -notcontains $_.SessionId })
    }
}

if (-not $SelfTest) {
    $entries = @{}
    foreach ($entry in $eligible) {
        if ($script:VerifiedIndex.ContainsKey($entry.Id)) { $entries[$entry.Id] = $script:VerifiedIndex[$entry.Id] }
    }
    try { Save-VerifiedIndex $indexPath $entries }
    catch { Write-Host "Verification index could not be saved ($($_.Exception.Message)). The next run will check full remote contents." }
}

Write-Host ""
if ($SelfTest -and $failed.Count -eq 0) { Write-Host "SELF-TEST PASS" }
Write-Host "Diagnostic upload summary:"
Write-Host "Uploaded: $($uploaded.Count)"
Write-Host "Recovered: $($recovered.Count)"
Write-Host "Skipped (already verified): $($skipped.Count)"
Write-Host "Failed: $($failed.Count)"
Write-Host "GitHub API: $script:NetworkCalls calls, $script:NetworkMillis ms"
if ($failed.Count -gt 0) {
    Write-Host "Failed sessions: $($failed -join ', ')"
    exit 1
}
Write-Host ""
Write-Host "GitHub:"
Write-Host "https://github.com/$Repo"
