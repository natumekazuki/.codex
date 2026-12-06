param(
    [string]$TemporaryRoot = [System.IO.Path]::GetTempPath()
)

$ErrorActionPreference = 'Stop'
if (-not $IsWindows) {
    throw 'This test requires Windows.'
}

function Invoke-HookCommand {
    param($Hook, [string]$Shell, [string]$InputJson, [string]$ProfilePath, $CodexPath)

    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardInput = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.StandardOutputEncoding = [System.Text.Encoding]::Latin1
    $startInfo.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $startInfo.Environment['USERPROFILE'] = $ProfilePath
    $startInfo.Environment.Remove('CODEX_HOME') | Out-Null
    if ($null -ne $CodexPath) {
        $startInfo.Environment['CODEX_HOME'] = $CodexPath
    }
    if ($Shell -eq 'cmd') {
        $startInfo.FileName = $env:COMSPEC
        $startInfo.Arguments = '/d /s /c "' + $Hook.commandWindows + '"'
    } else {
        $startInfo.FileName = (Get-Command pwsh).Source
        $startInfo.ArgumentList.Add('-NoProfile')
        $startInfo.ArgumentList.Add('-Command')
        $startInfo.ArgumentList.Add($Hook.commandWindows)
    }
    $process = [System.Diagnostics.Process]::new()
    $process.StartInfo = $startInfo
    try {
        $process.Start() | Out-Null
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $process.StandardInput.Write($InputJson)
        $process.StandardInput.Close()
        if (-not $process.WaitForExit($Hook.timeout * 1000)) {
            $process.Kill($true)
            $process.WaitForExit()
            throw "Hook timed out through $Shell after $($Hook.timeout)s."
        }
        $output = $stdout.GetAwaiter().GetResult()
        $errors = $stderr.GetAwaiter().GetResult()
        if ($process.ExitCode -ne 0 -or -not [string]::IsNullOrWhiteSpace($errors)) {
            throw "Hook failed through $Shell (exit $($process.ExitCode)): $errors"
        }
        return $output
    } finally {
        $process.Dispose()
    }
}

$repositoryRoot = Split-Path $PSScriptRoot -Parent
$hooks = (Get-Content -LiteralPath (Join-Path $repositoryRoot 'hooks.json') -Raw | ConvertFrom-Json -AsHashtable).hooks
if ($hooks.ContainsKey('UserPromptSubmit')) {
    throw 'Common rule reminders must not run on every prompt.'
}
$testRoot = Join-Path ([System.IO.Path]::GetFullPath($TemporaryRoot)) ('windows-hook-test-' + [guid]::NewGuid())
$profilePath = Join-Path $testRoot 'user profile'
$defaultCodexPath = Join-Path $profilePath '.codex'
$configuredCodexPath = Join-Path $testRoot 'configured codex home'
$checks = 0
try {
    foreach ($fixture in @($defaultCodexPath, $configuredCodexPath)) {
        $hookDirectory = Join-Path $fixture 'hooks'
        New-Item -ItemType Directory -Path $hookDirectory -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'implementation-restraint.ps1') -Destination $hookDirectory
    }
    $directHook = @{
        commandWindows = 'pwsh -NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $PSScriptRoot 'implementation-restraint.ps1') + '"'
        timeout = 5
    }
    foreach ($shell in @('cmd', 'pwsh')) {
        $expectedContext = Invoke-HookCommand $directHook $shell '{}' $profilePath $configuredCodexPath
        if (-not $expectedContext.Contains('~/.codex/AGENTS.md')) {
            throw "Direct reminder did not point to the shared entry point through $shell."
        }
        foreach ($codexPath in @($null, '', ' ', $configuredCodexPath)) {
            $hook = $hooks.SessionStart[0].hooks[0]
            $output = Invoke-HookCommand $hook $shell '{}' $profilePath $codexPath
            if (-not [string]::Equals($output, $expectedContext, [System.StringComparison]::Ordinal)) {
                throw "SessionStart did not return the expected context through $shell."
            }
            $checks++
        }
    }
    Write-Output "Windows hook launch checks passed: $checks"
} finally {
    $resolvedTestRoot = [System.IO.Path]::GetFullPath($testRoot)
    $resolvedParent = [System.IO.Path]::GetFullPath($TemporaryRoot).TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    if (-not $resolvedTestRoot.StartsWith($resolvedParent, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw 'Refusing to remove a test directory outside TemporaryRoot.'
    }
    if (Test-Path -LiteralPath $resolvedTestRoot) {
        Remove-Item -LiteralPath $resolvedTestRoot -Recurse -Force
    }
}
