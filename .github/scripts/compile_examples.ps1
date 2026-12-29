# Compile disposable copies only. Never execute or publish the output.
[CmdletBinding()]
param([Parameter(Mandatory)][ValidateSet('wix','inno','nsis')][string]$Engine)
$ErrorActionPreference = 'Stop'
$examples = Join-Path $PSScriptRoot '../../skills/windows-setup-design/examples'
$programs = ${env:ProgramFiles(x86)}
$tools = @{
    wix = "$env:RUNNER_TEMP/wix-tools/wix.exe"
    inno = "$programs/Inno Setup 6/ISCC.exe"
    nsis = "$programs/NSIS/makensis.exe"
}
$compiler = $tools[$Engine]
if (!(Test-Path -LiteralPath $compiler -PathType Leaf)) {
    $command = Get-Command (Split-Path $compiler -Leaf) -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if (!$command) {
        if ($Engine -eq 'wix' -or !$env:GITHUB_ACTIONS) { throw "Missing compiler for $Engine" }
        $message = "SKIPPED $Engine compilation: no preinstalled compiler. No build verified."
        Write-Host "::warning::$message"
        Add-Content -LiteralPath $env:GITHUB_STEP_SUMMARY -Value $message
        return
    }
    $compiler = $command.Source
}

$work = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
Push-Location $work
try {
    New-Item -ItemType Directory -Path payload | Out-Null
    Set-Content -LiteralPath payload/Example.exe -Value 'Inert compile fixture' -Encoding ascii
    $output = 'ExampleWorkspaceSetup-2.4.0-x64.exe'
    switch ($Engine) {
        wix {
            if ((& $compiler --version) -notmatch '^5\.') { throw 'Expected WiX 5' }
            $source = Get-Content "$examples/wix/Product.wxs" -Raw
            $source.Replace('PUT-YOUR-UPGRADE-GUID-HERE', [guid]::NewGuid().ToString()).Replace(
                'PUT-STABLE-COMPONENT-GUID-HERE', [guid]::NewGuid().ToString()) |
                Set-Content Product.wxs -Encoding utf8
            $output = 'Product.msi'
            & $compiler build Product.wxs -arch x64 -o $output
        }
        inno {
            $source = Get-Content "$examples/inno/example.iss" -Raw
            $source.Replace('PUT-YOUR-STABLE-APP-GUID-HERE', [guid]::NewGuid().ToString()) |
                Set-Content example.iss -Encoding utf8
            & $compiler "/O$work" example.iss
        }
        nsis {
            Copy-Item "$examples/nsis/example.nsi" .
            & $compiler example.nsi
        }
    }
    if ($LASTEXITCODE -ne 0 -or (Get-Item -LiteralPath $output).Length -eq 0) {
        throw "$Engine compile failed"
    }
    Write-Host "Compiled $output with $Engine"
}
finally {
    Pop-Location
    Remove-Item -LiteralPath $work -Recurse -Force
}
