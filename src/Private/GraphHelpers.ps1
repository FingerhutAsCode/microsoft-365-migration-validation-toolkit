# ---------------------------------------------------------------------
#  Graph helpers (PRIVATE)
#
#  Why raw tokens instead of Connect-MgGraph?
#  Connect-MgGraph keeps ONE global context per runspace, so you cannot
#  hold a Source-tenant and a Target-tenant connection at the same time.
#  Acquiring an app-only token per tenant and calling Graph REST directly
#  sidesteps that entirely and is ideal for an unattended Azure Function.
#
#  Tokens are cached on the context node and refreshed on expiry.
# ---------------------------------------------------------------------

function Get-GraphAccessToken {
    [CmdletBinding()]
    param(
        # A single Graph node from the context: @{ TenantId; ClientId; ClientSecret; CertThumbprint; Token; ExpiresOn }
        [Parameter(Mandatory)][hashtable]$Node
    )

    # Reuse a cached token until 2 minutes before expiry.
    if ($Node.Token -and $Node.ExpiresOn -gt [DateTime]::UtcNow.AddMinutes(2)) {
        return $Node.Token
    }

    if (-not $Node.ClientSecret) {
        # Production path uses a certificate (client assertion). Stubbed here on
        # purpose so the dev/secret path stays the single working example. See README.
        throw "Get-GraphAccessToken: certificate-based auth is not implemented in this skeleton. Provide a ClientSecret for the dev path, or wire up a client-assertion (cert) flow for production."
    }

    $body = @{
        client_id     = $Node.ClientId
        scope         = 'https://graph.microsoft.com/.default'
        client_secret = $Node.ClientSecret
        grant_type    = 'client_credentials'
    }

    $uri  = "https://login.microsoftonline.com/$($Node.TenantId)/oauth2/v2.0/token"
    $resp = Invoke-RestMethod -Method POST -Uri $uri -Body $body -ContentType 'application/x-www-form-urlencoded' -ErrorAction Stop

    $Node.Token     = $resp.access_token
    $Node.ExpiresOn = [DateTime]::UtcNow.AddSeconds([int]$resp.expires_in)
    return $Node.Token
}

function Invoke-MigGraphRequest {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Context,
        [ValidateSet('Source','Target')][string]$Tenant = 'Target',
        [ValidateSet('GET','POST','PATCH','PUT','DELETE')][string]$Method = 'GET',
        # Relative path, e.g. "/v1.0/users/jdoe@contoso.com?`$select=id,accountEnabled"
        [Parameter(Mandatory)][string]$Uri,
        $Body
    )

    $node  = $Context.Graph[$Tenant]
    if (-not $node) { throw "Invoke-MigGraphRequest: no Graph connection configured for tenant '$Tenant'." }
    $token = Get-GraphAccessToken -Node $node

    $full    = if ($Uri -match '^https?://') { $Uri } else { "https://graph.microsoft.com$Uri" }
    $headers = @{ Authorization = "Bearer $token"; 'Content-Type' = 'application/json' }

    $params = @{ Method = $Method; Uri = $full; Headers = $headers; ErrorAction = 'Stop' }
    if ($PSBoundParameters.ContainsKey('Body') -and $null -ne $Body) {
        $params.Body = ($Body | ConvertTo-Json -Depth 10 -Compress)
    }

    Invoke-RestMethod @params
}
