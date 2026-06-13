function Connect-MigrationContext {
    <#
    .SYNOPSIS
        Builds one context object holding every connection a test might need,
        so the orchestrator connects ONCE per run (not per test).
    .DESCRIPTION
        Designed for unattended execution (Azure Functions + Power Automate).
        Nothing here prompts interactively. Credentials are passed in - typically
        sourced from environment variables / Key Vault by the calling Function.

        Connections created:
          Graph (Source + Target)  - app-only tokens, acquired lazily on first use
          Exchange Online           - app-only (cert), one connection per tenant with a prefix
          Quest On Demand Migration - OdmApi module, connected to a project
          SharePoint                - written via the Target Graph token (no extra app)
    .NOTES
        Exchange Online app-only REQUIRES a certificate (secret is not supported by EXO).
        Quest requires the Migration Administrator role on the service account.
    #>
    [CmdletBinding()]
    param(
        # @{ TenantId; ClientId; ClientSecret }  (ClientSecret = dev path; cert = prod)
        [Parameter(Mandatory)][hashtable]$SourceGraph,
        [Parameter(Mandatory)][hashtable]$TargetGraph,

        # Optional Exchange Online app-only connection details (cert-based).
        # @{ Organization; AppId; CertThumbprint }  for each tenant.
        [hashtable]$SourceExo,
        [hashtable]$TargetExo,

        # Optional Quest ODM connection.
        # @{ OrganizationId; ProjectName; TenantId; Region;
        #    UserName; Password; UseIntegratedWindowsAuth }
        # Connect-OdmService has no app-only/cert auth path - see the NOTE
        # in the ConnectQuest block below before wiring this up for unattended runs.
        [hashtable]$Quest,

        # SharePoint list target for writeback. @{ SiteId; ListId }
        # SiteId  = "{hostname},{spsiteid},{spwebid}"  (Graph composite id)
        # ListId  = the list's GUID or display name
        [hashtable]$SharePoint,

        [switch]$ConnectExo,
        [switch]$ConnectQuest
    )

    $questTenantId = $null
    $questOrganizationId = $null
    $questProjectName = $null
    if ($Quest) {
        $questTenantId = if ($Quest.ContainsKey('TenantId')) { $Quest.TenantId } else { $Quest.QuestTenantId }
        $questOrganizationId = if ($Quest.ContainsKey('OrganizationId')) { $Quest.OrganizationId } else { $Quest.QuestOrganizationId }
        $questProjectName = if ($Quest.ContainsKey('ProjectName')) { $Quest.ProjectName } else { $Quest.QuestProjectName }
    }
    # NOTE: deliberately NOT copied onto $ctx.Quest - these are auth secrets,
    # used only for the connect call below, never persisted on the returned context.
    $questUserName = if ($Quest -and $Quest.ContainsKey('UserName')) { $Quest.UserName } else { $null }
    $questPassword = if ($Quest -and $Quest.ContainsKey('Password')) { $Quest.Password } else { $null }

    $ctx = @{
        Graph = @{
            Source = @{ TenantId=$SourceGraph.TenantId; ClientId=$SourceGraph.ClientId; ClientSecret=$SourceGraph.ClientSecret; CertThumbprint=$SourceGraph.CertThumbprint; Token=$null; ExpiresOn=[DateTime]::MinValue }
            Target = @{ TenantId=$TargetGraph.TenantId; ClientId=$TargetGraph.ClientId; ClientSecret=$TargetGraph.ClientSecret; CertThumbprint=$TargetGraph.CertThumbprint; Token=$null; ExpiresOn=[DateTime]::MinValue }
        }
        Exo        = @{ SourcePrefix='Src'; TargetPrefix='Tgt'; SourceConnected=$false; TargetConnected=$false }
        Quest      = @{ Connected=$false; ProjectName=$questProjectName; TenantId=$questTenantId; OrganizationId=$questOrganizationId }
        SharePoint = @{ SiteId=$SharePoint.SiteId; ListId=$SharePoint.ListId; Enabled=[bool]$SharePoint }
    }

    # --- Exchange Online (cert-based app-only, one per tenant, prefixed) ---
    if ($ConnectExo) {
        if (-not (Get-Module -ListAvailable ExchangeOnlineManagement)) {
            throw "ExchangeOnlineManagement module not installed. Install-Module ExchangeOnlineManagement"
        }
        Import-Module ExchangeOnlineManagement -ErrorAction Stop

        if ($SourceExo) {
            # Cmdlets become Get-SrcMailbox, Get-SrcCalendarProcessing, etc.
            Connect-ExchangeOnline -AppId $SourceExo.AppId -CertificateThumbprint $SourceExo.CertThumbprint `
                -Organization $SourceExo.Organization -Prefix $ctx.Exo.SourcePrefix -ShowBanner:$false -ErrorAction Stop
            $ctx.Exo.SourceConnected = $true
        }
        if ($TargetExo) {
            # Cmdlets become Get-TgtMailbox, Get-TgtMailbox -PropertySets ..., etc.
            Connect-ExchangeOnline -AppId $TargetExo.AppId -CertificateThumbprint $TargetExo.CertThumbprint `
                -Organization $TargetExo.Organization -Prefix $ctx.Exo.TargetPrefix -ShowBanner:$false -ErrorAction Stop
            $ctx.Exo.TargetConnected = $true
        }
    }

    # --- Quest On Demand Migration (OdmApi module) ---
    if ($ConnectQuest -and $Quest) {
        $missingQuestFields = @()
        if ([string]::IsNullOrWhiteSpace([string]$ctx.Quest.OrganizationId)) { $missingQuestFields += 'OrganizationId/QUEST_ORGANIZATION_ID' }
        if ([string]::IsNullOrWhiteSpace([string]$ctx.Quest.ProjectName)) { $missingQuestFields += 'ProjectName/QUEST_PROJECT' }
        if ($missingQuestFields.Count -gt 0) {
            throw "ConnectQuest requested but missing Quest settings: $($missingQuestFields -join ', ')"
        }

        if (-not (Get-Module -ListAvailable OdmApi)) {
            throw "OdmApi module not installed. Install-Module OdmApi -Repository PSGallery"
        }
        Import-Module OdmApi -ErrorAction Stop

        # Verified against the installed OdmApi 2.1.365: Connect-OdmService has
        # NO app-only/cert/client-credentials path. Its only auth options are
        #   - interactive (no credentials - opens a browser/device-code prompt)
        #   - UserName/Password ("requires disabled MFA. Works only for work
        #     and school accounts" - per the cmdlet's own help; TenantId is
        #     required ONLY for this path)
        #   - UseIntegratedWindowsAuth (WAM - Windows 10+/Server 2019+, needs
        #     an interactive desktop session)
        # None of these are a clean fit for "unattended" (Azure Functions /
        # Power Automate) execution as this function's docstring promises.
        # UserName/Password against an MFA-exempted service account is the
        # least-bad headless option; treat that exemption as a real security
        # trade-off and source the password from Key Vault (never literals).
        $connectParams = @{}
        if ($Quest.ContainsKey('Region') -and $Quest.Region) { $connectParams.Region = $Quest.Region }

        if ($Quest.ContainsKey('UseIntegratedWindowsAuth') -and $Quest.UseIntegratedWindowsAuth) {
            $connectParams.UseIntegratedWindowsAuth = $true
        }
        elseif ($questUserName) {
            if ([string]::IsNullOrWhiteSpace([string]$questTenantId)) {
                throw "ConnectQuest with UserName/Password requires Quest.TenantId (Connect-OdmService -TenantId is mandatory for that auth path)."
            }
            $connectParams.UserName = $questUserName
            $connectParams.Password = $questPassword
            $connectParams.TenantId = $questTenantId
        }
        elseif ($questTenantId) {
            $connectParams.TenantId = $questTenantId
        }

        Connect-OdmService @connectParams -ErrorAction Stop
        Select-OdmOrganization -OrganizationId $ctx.Quest.OrganizationId -ErrorAction Stop

        # Select-OdmProject takes -ProjectId <string> or -Project <OdmProject>,
        # NOT a project-name string - resolve the configured value to its project
        # first. The configured value (Quest.ProjectName / QUEST_PROJECT) may hold
        # EITHER the project's display name OR its raw ODM project id - the '_id'
        # is an opaque ~20-char Elasticsearch doc id (e.g. 'xEqCRZcBPYz455ATm_Mx'),
        # not a human-readable string, and it's easy to copy the wrong one out of
        # the ODM console URL. Get-OdmProject -Name does an exact term match on
        # name._raw and silently returns nothing for an id, so try -ProjectId
        # first (unambiguous exact match), then fall back to -Name.
        $projectKey = $ctx.Quest.ProjectName
        $project = Get-OdmProject -ProjectId $projectKey | Select-Object -First 1
        if (-not $project) {
            $project = Get-OdmProject -Name $projectKey | Select-Object -First 1
        }
        if (-not $project) {
            throw "Quest ODM project '$projectKey' was not found (tried matching by id and by name) in organization $($ctx.Quest.OrganizationId)."
        }
        Select-OdmProject -ProjectId $project.Id -ErrorAction Stop

        $ctx.Quest.Connected = $true
    }

    return $ctx
}
