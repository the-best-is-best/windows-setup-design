<#
.SYNOPSIS
Read-only check of a signed update manifest and, optionally, its package.

.DESCRIPTION
Verifies a detached RSA-PSS/SHA-256 signature over the exact manifest bytes
before parsing any JSON, then checks product, channel, architecture, expiry,
release sequence, origin and size. With -PackagePath it also checks the size,
SHA-256 and Authenticode publisher of the package. It downloads and runs nothing.
Any failed check throws.

The public key and all expected values must come from the installed product,
never from the feed. After an elevated process copies the package into an
administrator-only folder, it must repeat the package checks on that copy.

.NOTES
The key is an RSA public key in .NET XML form. Key rotation by key_id, revocation
policy, downloading and staging are left to the updater that uses this pattern.
Tested on Windows PowerShell 5.1 by .github/scripts/test_examples.ps1 using throwaway test keys and files.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ManifestPath,
    [Parameter(Mandatory = $true)][string]$SignaturePath,
    [Parameter(Mandatory = $true)][string]$PublicKeyXmlPath,
    [Parameter(Mandatory = $true)][string]$ExpectedKeyId,
    [Parameter(Mandatory = $true)][string]$ExpectedProductId,
    [Parameter(Mandatory = $true)][string]$ExpectedChannel,
    [Parameter(Mandatory = $true)][string]$ExpectedArch,
    [Parameter(Mandatory = $true)][string]$ExpectedSignerSubject,
    [Parameter(Mandatory = $true)][long]$InstalledSequence,
    [Parameter(Mandatory = $true)][string[]]$AllowedHosts,
    [long]$MaxPackageBytes = 1GB,
    [string]$PackagePath
)

$ErrorActionPreference = 'Stop'
$maxManifestBytes = 64KB

function Assert-Check([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw "Update rejected: $Message" }
}

# 1. Authenticate the raw bytes before parsing them.
$manifestFile = Get-Item -LiteralPath $ManifestPath
Assert-Check ($manifestFile.Length -le $maxManifestBytes) 'manifest is too large'
$manifestBytes = [System.IO.File]::ReadAllBytes($manifestFile.FullName)
$signature = [System.IO.File]::ReadAllBytes((Get-Item -LiteralPath $SignaturePath).FullName)

$rsa = New-Object System.Security.Cryptography.RSACng
try {
    $rsa.FromXmlString([System.IO.File]::ReadAllText((Get-Item -LiteralPath $PublicKeyXmlPath).FullName))
    $signatureValid = $rsa.VerifyData(
        $manifestBytes,
        $signature,
        [System.Security.Cryptography.HashAlgorithmName]::SHA256,
        [System.Security.Cryptography.RSASignaturePadding]::Pss)
}
finally {
    $rsa.Dispose()
}
Assert-Check $signatureValid 'manifest signature is not valid'

# 2. Check the authenticated metadata against local expectations.
$manifest = [System.Text.Encoding]::UTF8.GetString($manifestBytes) | ConvertFrom-Json
Assert-Check ($manifest.schema_version -eq 1) 'unsupported schema version'
Assert-Check ($manifest.key_id -ceq $ExpectedKeyId) 'unexpected key id'
Assert-Check ($manifest.product_id -ceq $ExpectedProductId) 'wrong product'
Assert-Check ($manifest.channel -ceq $ExpectedChannel) 'wrong channel'
Assert-Check ($manifest.arch -ceq $ExpectedArch) 'wrong architecture'
Assert-Check ([long]$manifest.release_sequence -gt $InstalledSequence) 'release is not newer'

# PowerShell 7 converts ISO dates to DateTime; Windows PowerShell keeps strings.
if ($manifest.expires_at -is [datetime]) {
    $expiresUtc = $manifest.expires_at.ToUniversalTime()
}
else {
    $expiresUtc = [System.DateTimeOffset]::Parse(
        [string]$manifest.expires_at,
        [System.Globalization.CultureInfo]::InvariantCulture,
        [System.Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime
}
Assert-Check ($expiresUtc -gt [datetime]::UtcNow) 'manifest has expired'

$packageUri = $null
$uriValid = [uri]::TryCreate([string]$manifest.url, [System.UriKind]::Absolute, [ref]$packageUri)
Assert-Check ($uriValid -and $packageUri.Scheme -eq 'https') 'package URL is not HTTPS'
Assert-Check ($AllowedHosts -contains $packageUri.Host) 'package host is not allowed'

$expectedSize = [long]$manifest.size_bytes
Assert-Check ($expectedSize -gt 0 -and $expectedSize -le $MaxPackageBytes) 'package size is out of range'
Assert-Check ([string]$manifest.sha256 -match '\A[0-9A-Fa-f]{64}\z') 'SHA-256 is malformed'
Assert-Check ($manifest.expected_signer_subject -ceq $ExpectedSignerSubject) 'unexpected publisher in manifest'

# 3. Check the package itself when one is supplied.
if ($PackagePath) {
    $package = Get-Item -LiteralPath $PackagePath
    Assert-Check ($package.Length -eq $expectedSize) 'package size does not match'
    $actualHash = (Get-FileHash -LiteralPath $package.FullName -Algorithm SHA256).Hash
    Assert-Check ($actualHash -eq $manifest.sha256) 'package SHA-256 does not match'
    $authenticode = Get-AuthenticodeSignature -LiteralPath $package.FullName
    Assert-Check ($authenticode.Status -eq 'Valid') "Authenticode status is $($authenticode.Status)"
    Assert-Check ($authenticode.SignerCertificate.Subject -ceq $ExpectedSignerSubject) 'wrong Authenticode publisher'
}

[pscustomobject]@{
    ProductId       = $manifest.product_id
    Version         = $manifest.version
    ReleaseSequence = [long]$manifest.release_sequence
    PackageUrl      = $packageUri.AbsoluteUri
    PackageChecked  = [bool]$PackagePath
}
