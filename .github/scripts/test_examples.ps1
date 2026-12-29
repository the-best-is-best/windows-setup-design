# Runs the two read-only PowerShell examples, including cases that must fail.
# Uses a throwaway key and temporary files; installs and changes nothing else.
# Pass -SignedFile to choose the Authenticode-signed file used as the package.
param([string]$SignedFile = (Get-Process -Id $PID).Path)

$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$examples = Join-Path $root 'skills/windows-setup-design/examples/powershell'
$portScript = Join-Path $examples 'Test-PortAvailable.ps1'
$manifestScript = Join-Path $examples 'Test-UpdateManifest.ps1'
$script:passed = 0

function Confirm-True([string]$Name, [bool]$Condition) {
    if (-not $Condition) { throw "FAILED: $Name" }
    $script:passed++
    Write-Host "ok  $Name"
}

function Confirm-Rejected([string]$Name, [string]$Expected, [scriptblock]$Action) {
    $message = $null
    try { & $Action | Out-Null } catch { $message = $_.Exception.Message }
    Confirm-True "$Name -> $message" ($null -ne $message -and $message -like "*$Expected*")
}

# Port preflight
$loopback = [System.Net.IPAddress]::Loopback
$busy = New-Object System.Net.Sockets.TcpListener($loopback, 0)
$busy.Start()
$port = $busy.LocalEndpoint.Port
try {
    Confirm-True 'busy loopback port is reported' (-not (& $portScript -Port $port -Address $loopback).Available)
    Confirm-True 'wildcard conflicts with loopback listener' (-not (& $portScript -Port $port).Available)
}
finally { $busy.Stop() }
Confirm-True 'released port is available' (& $portScript -Port $port -Address $loopback).Available
$foreign = & $portScript -Port $port -Address '192.0.2.1'
Confirm-True "address not on this machine -> $($foreign.Reason)" ($foreign.Reason -like 'BindFailed:*')

# Update manifest
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
$rsa = New-Object System.Security.Cryptography.RSACng(2048)
try {
    $manifestPath = Join-Path $temp 'manifest.json'
    $signaturePath = Join-Path $temp 'manifest.sig'
    $keyPath = Join-Path $temp 'public.xml'
    [System.IO.File]::WriteAllText($keyPath, $rsa.ToXmlString($false))
    $signer = Get-AuthenticodeSignature -LiteralPath $SignedFile
    if ($signer.Status -ne 'Valid') { throw "Test needs a signed file; $SignedFile is $($signer.Status)" }

    function Write-Manifest([hashtable]$Changes = @{}, [string]$Prefix = "") {
        $data = @{
            schema_version = 1; key_id = 'test-key'; product_id = 'com.example.workspace'
            channel = 'stable'; arch = 'x64'; release_sequence = 42; version = '2.4.0'
            expires_at = [datetime]::UtcNow.AddDays(1).ToString('yyyy-MM-ddTHH:mm:ssZ')
            url = 'https://downloads.example.com/setup.exe'
            size_bytes = (Get-Item -LiteralPath $SignedFile).Length
            sha256 = (Get-FileHash -LiteralPath $SignedFile -Algorithm SHA256).Hash
            expected_signer_subject = $signer.SignerCertificate.Subject
        }
        foreach ($key in $Changes.Keys) { $data[$key] = $Changes[$key] }
        $json = $data | ConvertTo-Json
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($json.Insert(1, $Prefix))
        [System.IO.File]::WriteAllBytes($manifestPath, $bytes)
        [System.IO.File]::WriteAllBytes($signaturePath, $rsa.SignData($bytes,
            [System.Security.Cryptography.HashAlgorithmName]::SHA256,
            [System.Security.Cryptography.RSASignaturePadding]::Pss))
    }

    $common = @{
        ManifestPath = $manifestPath; SignaturePath = $signaturePath; PublicKeyXmlPath = $keyPath
        ExpectedKeyId = 'test-key'; ExpectedProductId = 'com.example.workspace'
        ExpectedChannel = 'stable'; ExpectedArch = 'x64'; InstalledSequence = 41
        ExpectedSignerSubject = $signer.SignerCertificate.Subject
        AllowedHosts = @('downloads.example.com'); PackagePath = $SignedFile
    }

    Write-Manifest
    Confirm-True 'valid manifest and package accepted' (& $manifestScript @common).PackageChecked

    $bytes = [System.IO.File]::ReadAllBytes($manifestPath)
    [System.IO.File]::WriteAllBytes($manifestPath, $bytes + [byte]32)
    Confirm-Rejected 'one extra byte' 'signature is not valid' { & $manifestScript @common }

    Write-Manifest @{} '"schema_version":1,'
    Confirm-Rejected 'duplicate key' 'duplicate schema_version' { & $manifestScript @common }
    Write-Manifest @{ package_type = 'full'; min_supported_version = '1.0.0'
        published_at = '2020-01-01T00:00:00Z'; release_notes_url = 'https://downloads.example.com/notes' }
    $metadata = $common.Clone()
    $metadata.Remove('PackagePath')
    Confirm-True 'metadata alone leaves package unchecked' (-not (& $manifestScript @metadata).PackageChecked)

    $cases = @(
        @('notes origin', 'host is not allowed', @{ release_notes_url = 'https://unlisted.example.com/notes' }),
        @('string schema', 'schema_version', @{ schema_version = '1' }),
        @('boolean sequence', 'release_sequence', @{ release_sequence = $true }),
        @('fractional size', 'size_bytes', @{ size_bytes = 10.5 }),
        @('array product', 'product_id', @{ product_id = @('com.example.workspace') }),
        @('null version', 'version', @{ version = $null }),
        @('missing timezone', 'expires_at', @{ expires_at = '2099-01-01T00:00:00' }),
        @('invalid date', 'expires_at', @{ expires_at = '2099-02-30T00:00:00Z' }),
        @('command', 'unknown field', @{ command = 'ignored' }),
        @('arguments', 'unknown field', @{ install_arguments = '/quiet' }),
        @('URL credentials', 'unsafe', @{ url = 'https://user@downloads.example.com/file' }),
        @('URL port', 'unsafe', @{ url = 'https://downloads.example.com:8443/file' }),
        @('unknown key', 'key id', @{ key_id = 'other' }),
        @('wrong product', 'wrong product', @{ product_id = 'com.example.other' }),
        @('wrong channel', 'wrong channel', @{ channel = 'beta' }),
        @('wrong architecture', 'wrong architecture', @{ arch = 'arm64' }),
        @('replayed release', 'not newer', @{ release_sequence = 41 }),
        @('expired manifest', 'expired', @{ expires_at = '2020-01-01T00:00:00Z' }),
        @('HTTP URL', 'not HTTPS', @{ url = 'http://downloads.example.com/setup.exe' }),
        @('unlisted host', 'host is not allowed', @{ url = 'https://evil.example.net/setup.exe' }),
        @('oversized package', 'out of range', @{ size_bytes = 5GB }),
        @('wrong size', 'size does not match', @{ size_bytes = 10 }),
        @('wrong hash', 'SHA-256 does not match', @{ sha256 = ('0' * 64) }),
        @('wrong publisher', 'publisher in manifest', @{ expected_signer_subject = 'CN=Other' })
    )
    foreach ($case in $cases) {
        Write-Manifest $case[2]
        Confirm-Rejected $case[0] $case[1] { & $manifestScript @common }
    }

    [IO.File]::WriteAllBytes($manifestPath, [byte[]]::new(65537))
    Confirm-Rejected 'manifest bound' 'manifest is too large' { & $manifestScript @common }
    Write-Manifest
    [IO.File]::WriteAllBytes($signaturePath, [byte[]]::new(1025))
    Confirm-Rejected 'signature bound' 'signature is too large' { & $manifestScript @common }

    # An unsigned package must fail even when its size and hash are correct.
    $unsigned = Join-Path $temp 'unsigned.exe'
    [System.IO.File]::WriteAllBytes($unsigned, [byte[]](77, 90, 0, 0))
    Write-Manifest @{ size_bytes = 4; sha256 = (Get-FileHash -LiteralPath $unsigned -Algorithm SHA256).Hash }
    $common.PackagePath = $unsigned
    Confirm-Rejected 'unsigned package' 'Authenticode status' { & $manifestScript @common }
}
finally {
    $rsa.Dispose()
    Remove-Item -LiteralPath $temp -Recurse -Force
}

Write-Host "All $script:passed example checks passed on PowerShell $($PSVersionTable.PSVersion)"
