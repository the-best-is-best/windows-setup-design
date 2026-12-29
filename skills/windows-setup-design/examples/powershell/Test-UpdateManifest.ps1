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
function Read-BoundedFile([string]$Path, [int]$Limit, [string]$Label) {
    $stream = [IO.File]::OpenRead((Get-Item -LiteralPath $Path).FullName)
    try {
        $reader = [IO.BinaryReader]::new($stream)
        $bytes = $reader.ReadBytes($Limit + 1)
        Assert-Check ($bytes.Length -le $Limit) "$Label is too large"
        Assert-Check ($bytes.Length -gt 0) "$Label is empty"
        return ,$bytes
    }
    finally { $stream.Dispose() }
}

$utf8 = [Text.UTF8Encoding]::new($false, $true)
$manifestBytes = Read-BoundedFile $ManifestPath $maxManifestBytes 'manifest'
$signature = Read-BoundedFile $SignaturePath 1024 'signature'
$keyBytes = Read-BoundedFile $PublicKeyXmlPath 16KB 'public key'

$rsa = New-Object System.Security.Cryptography.RSACng
try {
    $rsa.FromXmlString($utf8.GetString($keyBytes))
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
# This starter accepts only a flat object with literal ASCII field names.
# Check the wire types before ConvertFrom-Json can coerce dates or collapse keys.
$json = $utf8.GetString($manifestBytes)
$integers = @('schema_version', 'release_sequence', 'size_bytes')
$strings = @('key_id', 'product_id', 'channel', 'arch', 'version', 'expires_at',
             'url', 'sha256', 'expected_signer_subject')
$optional = @('published_at', 'min_supported_version', 'package_type', 'release_notes_url')
$allowed = $integers + $strings + $optional
$seen = @{}
$space = '[ \t\r\n]*'
$start = [regex]::Match($json, "\A$space\{")
Assert-Check $start.Success 'expected a manifest object'
$offset = $start.Length
$field = [regex]('\G' + $space + '"([a-z0-9_]+)"' + $space + ':' + $space)
$string = [regex]'\G"(?:[^"\\\x00-\x1f]|\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4}))*"'
$integer = [regex]'\G[1-9][0-9]{0,18}'
$end = [regex]("\G$space([,}])$space")
do {
    $match = $field.Match($json, $offset)
    Assert-Check $match.Success 'invalid field name'
    $name = $match.Groups[1].Value
    Assert-Check ($allowed -ccontains $name) 'unknown field'
    Assert-Check (-not $seen.ContainsKey($name)) "duplicate $name"
    $seen[$name] = $true
    $offset += $match.Length
    $pattern = if ($integers -contains $name) { $integer } else { $string }
    $value = $pattern.Match($json, $offset)
    Assert-Check $value.Success "invalid $name"
    $offset += $value.Length
    $delimiter = $end.Match($json, $offset)
    Assert-Check $delimiter.Success "invalid $name"
    $offset += $delimiter.Length
} while ($delimiter.Groups[1].Value -eq ',')
Assert-Check ($offset -eq $json.Length) 'trailing manifest data'

$options = @{}
if ((Get-Command ConvertFrom-Json).Parameters.ContainsKey('DateKind')) {
    $options.DateKind = 'String'
}
$manifest = ConvertFrom-Json -InputObject $json @options
foreach ($name in $integers) {
    Assert-Check ($manifest.$name -is [int] -or $manifest.$name -is [long]) "invalid $name"
}
foreach ($name in $strings + $optional) {
    if ($optional -contains $name -and !$seen[$name]) { continue }
    $value = $manifest.$name
    Assert-Check ($value -is [string] -and ![string]::IsNullOrWhiteSpace($value) -and
        $value -notmatch '[\x00-\x1f]') "invalid $name"
}
Assert-Check (!$seen.package_type -or $manifest.package_type -ceq 'full') 'unsupported package type'
Assert-Check ($manifest.schema_version -eq 1) 'unsupported schema version'
Assert-Check ($manifest.key_id -ceq $ExpectedKeyId) 'unexpected key id'
Assert-Check ($manifest.product_id -ceq $ExpectedProductId) 'wrong product'
Assert-Check ($manifest.channel -ceq $ExpectedChannel) 'wrong channel'
Assert-Check ($manifest.arch -ceq $ExpectedArch) 'wrong architecture'
Assert-Check ([long]$manifest.release_sequence -gt $InstalledSequence) 'release is not newer'

function Convert-FeedTime([string]$Name) {
    $time = [datetimeoffset]::MinValue
    $valid = [datetimeoffset]::TryParseExact($manifest.$Name, "yyyy-MM-dd'T'HH:mm:ss'Z'",
        [cultureinfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$time)
    Assert-Check $valid "invalid $Name"
    return $time.UtcDateTime
}
$expiresUtc = Convert-FeedTime 'expires_at'
Assert-Check ($expiresUtc -gt [datetime]::UtcNow) 'manifest has expired'
if ($seen.published_at) {
    Assert-Check ((Convert-FeedTime 'published_at') -lt $expiresUtc) 'invalid publication time'
}

function Test-FeedUri([string]$Url) {
    $uri = $null
    $valid = [uri]::TryCreate($Url, [UriKind]::Absolute, [ref]$uri)
    Assert-Check ($valid -and $uri.Scheme -eq 'https') 'package URL is not HTTPS'
    Assert-Check ($Url -cmatch '\Ahttps://[A-Za-z0-9.-]+(:443)?/' -and
        $Url -notmatch '[\\\s#]' -and $uri.IsDefaultPort -and !$uri.UserInfo) 'unsafe URL'
    Assert-Check ($AllowedHosts -contains $uri.IdnHost) 'package host is not allowed'
    return $uri
}
$packageUri = Test-FeedUri $manifest.url
if ($seen.release_notes_url) { $null = Test-FeedUri $manifest.release_notes_url }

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
