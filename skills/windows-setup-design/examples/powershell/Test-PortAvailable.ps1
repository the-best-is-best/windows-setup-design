<#
.SYNOPSIS
Read-only preflight: reports whether a TCP port can be bound on this machine now.

.DESCRIPTION
Checks existing listeners, then binds and releases the port with exclusive use.
No firewall rule, service or file is changed. The answer can become stale at any
time, so run it again immediately before starting the service and still handle a
bind failure in the service itself.

.EXAMPLE
.\Test-PortAvailable.ps1 -Port 8443 -Address 127.0.0.1

.NOTES
Tested on Windows PowerShell 5.1 by .github/scripts/test_examples.ps1 (loopback only, read-only).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidateRange(1, 65535)][int]$Port,
    [System.Net.IPAddress]$Address = [System.Net.IPAddress]::Any
)

$ErrorActionPreference = 'Stop'

function Test-IsWildcard([System.Net.IPAddress]$Candidate) {
    return $Candidate.Equals([System.Net.IPAddress]::Any) -or
           $Candidate.Equals([System.Net.IPAddress]::IPv6Any)
}

# A wildcard listener and a specific-address listener on the same port are
# treated as a conflict, even in cases where Windows would allow both.
$properties = [System.Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties()
$conflicts = @($properties.GetActiveTcpListeners() | Where-Object {
    $_.Port -eq $Port -and (
        $_.Address.Equals($Address) -or
        (Test-IsWildcard $_.Address) -or
        (Test-IsWildcard $Address)
    )
})

$reason = $null
if ($conflicts.Count -gt 0) {
    $reason = 'ListenerExists'
}
else {
    # Catches excluded port ranges and addresses that this machine does not own.
    $listener = New-Object System.Net.Sockets.TcpListener($Address, $Port)
    $listener.ExclusiveAddressUse = $true
    try {
        $listener.Start()
    }
    catch {
        $socketError = $_.Exception.GetBaseException()
        if ($socketError -isnot [System.Net.Sockets.SocketException]) { throw }
        $reason = "BindFailed:$($socketError.SocketErrorCode)"
    }
    finally {
        $listener.Stop()
    }
}

[pscustomobject]@{
    Address   = $Address.ToString()
    Port      = $Port
    Available = ($null -eq $reason)
    Reason    = $reason
}
