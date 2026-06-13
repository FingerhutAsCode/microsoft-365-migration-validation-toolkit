# ---------------------------------------------------------------------
#  Quest ODM helpers (PRIVATE)
#
#  Shared lookups for the Quest-dependent tests (System='Quest' in the
#  registry). Verified against the installed OdmApi 2.1.365 module
#  (OdmAPI.Types.Accounts.ps1 / OdmAPI.ReadFunctions.ps1 / OdmAPI.WriteFunctions.ps1):
#
#    Get-OdmObject -All   -> [OdmObject[]] (Accounts workload). Real properties
#    used here: .TargetUserPrincipalName (json 'targetUserPrincipalName'),
#    .ObjectStatus, .MailMigrationStatus (json 'odmeStatus'), .OneDriveStatus,
#    and the hidden .Tasks (OdmObjectTask[]: .Id + .Status only - populated
#    when -IncludeAllProperties is passed).
#
#    Get-OdmTask -Type <name> -> [OdmTask[]] filtered server-side on the
#    task's display type (e.g. 'Mail Migration', 'Meeting Link Migration',
#    'Group Membership Migration' - see $QmmpTaskTypeToTaskType in
#    OdmAPI.CommonFunctions.ps1 for the full type-name list).
#
#  Confirmed-real status string literals (found in the module's own source,
#  not guessed): 'Completed', 'Failed', 'New', and - for object/State fields
#  on other workloads - 'Discovered'/'Matched'/'Mapped'. Anything else
#  (in-progress states) wasn't discoverable from source and should be
#  confirmed against a live ODM project before tightening these checks.
# ---------------------------------------------------------------------

function Get-OdmTargetObject {
    <#
    .SYNOPSIS
        Looks up the Quest ODM account object whose TargetUserPrincipalName
        matches the given (target-tenant) UPN.
    .DESCRIPTION
        $Upn throughout this module is the target-tenant UPN (the lookup key
        the orchestrator passes in - see the identity note in
        Test-HiddenFromSourceGal.ps1). OdmObject.TargetUserPrincipalName is
        the matching field on the Quest side once the source object has been
        matched/mapped to its target.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Upn,
        [switch]$IncludeAllProperties
    )

    Get-OdmObject -All -IncludeAllProperties:$IncludeAllProperties |
        Where-Object { $_.TargetUserPrincipalName -eq $Upn } |
        Select-Object -First 1
}

function Get-OdmObjectTaskStatus {
    <#
    .SYNOPSIS
        Resolves the per-object status of a specific named ODM task type
        (e.g. 'Meeting Link Migration', 'Group Membership Migration') for
        the given object.
    .DESCRIPTION
        OdmObject.Tasks (populated via -IncludeAllProperties) is a thin
        Id+Status link list - it doesn't carry the task's display name or
        type. To know *which* linked task is the one we care about, cross-
        reference those Ids against the project's tasks of the requested type
        (Get-OdmTask -Type ... returns full OdmTask objects, including .Type).

        Returns the matching OdmObjectTask (.Id, .Status), or $null if the
        object isn't linked to any task of that type.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Object,
        [Parameter(Mandatory)][string]$TaskType
    )

    $tasksOfType = @(Get-OdmTask -Type $TaskType -All)
    if ($tasksOfType.Count -eq 0) { return $null }

    $taskIds = @($tasksOfType | ForEach-Object { $_.Id })
    return @($Object.Tasks) | Where-Object { $_.Id -in $taskIds } | Select-Object -First 1
}

function Test-OdmLinkedTaskHealth {
    <#
    .SYNOPSIS
        Shared Pass/Fail/Warning logic for tests that hinge on a single named
        ODM task being linked to the object and Completed (CUT-004, CUT-010).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Object,
        [Parameter(Mandatory)][hashtable]$TestMeta,
        [Parameter(Mandatory)][string]$TaskType
    )

    $task = Get-OdmObjectTaskStatus -Object $Object -TaskType $TaskType
    if (-not $task) {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected "Linked to a completed '$TaskType' task" `
            -Actual "Not linked to a '$TaskType' task" `
            -Detail "objectId=$($Object.Id)"
    }

    switch ($task.Status) {
        'Completed' {
            return New-MigrationTestResult @TestMeta -Status 'Pass' `
                -Expected 'Completed' -Actual $task.Status
        }
        'Failed' {
            return New-MigrationTestResult @TestMeta -Status 'Fail' `
                -Expected 'Completed' -Actual $task.Status
        }
        default {
            return New-MigrationTestResult @TestMeta -Status 'Warning' `
                -Expected 'Completed' -Actual $task.Status `
                -Detail "'$TaskType' task is still running for this object."
        }
    }
}

function Test-OdmMailMigrationHealth {
    <#
    .SYNOPSIS
        Shared Pass/Fail/Warning logic for "Mailbox Copy Healthy" (PRE-009)
        and "Final Mailbox Copy Healthy" (CUT-002) - identical signal, the
        registry just asks for a stricter bar at cutover ("final-pass threshold").
    .DESCRIPTION
        Reads OdmObject.MailMigrationStatus (json 'odmeStatus') plus the
        processed/estimated/error counters Quest tracks alongside it
        (.MailMigrationProcessed/.MailMigrationEstimated/.MailMigrationErrors).
        Pre-cutover, "healthy" means progressing without item errors;
        at cutover (-RequireCompletion) it must additionally have finished.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Object,
        [Parameter(Mandatory)][hashtable]$TestMeta,
        [switch]$RequireCompletion
    )

    $status = $Object.MailMigrationStatus
    $errors = $Object.MailMigrationErrors
    $detail = "odmeStatus=$status; processed=$($Object.MailMigrationProcessed)/$($Object.MailMigrationEstimated); errors=$errors"
    $bar    = if ($RequireCompletion) { 'Completed, no item errors' } else { 'Progressing, no item errors' }

    if ($status -eq 'Failed') {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected $bar -Actual $status -Detail $detail
    }

    if ($errors) {
        return New-MigrationTestResult @TestMeta -Status 'Warning' `
            -Expected $bar -Actual "$status ($errors item error(s))" -Detail $detail
    }

    if ($RequireCompletion -and $status -ne 'Completed') {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected $bar -Actual $status -Detail $detail
    }

    return New-MigrationTestResult @TestMeta -Status 'Pass' `
        -Expected $bar -Actual $status -Detail $detail
}

function Test-OdmOneDriveMigrationHealth {
    <#
    .SYNOPSIS
        Shared Pass/Fail/Warning logic for "OneDrive Copy Healthy" (PRE-010)
        and "Final OneDrive Sync Healthy" (CUT-007) - same pairing as the
        mailbox checks above ("final-pass threshold" = stricter at cutover).
    .DESCRIPTION
        OdmObject doesn't expose a OneDrive item-error counter the way mail
        migration does, so health here is judged on .OneDriveStatus (json
        'oneDriveStatus') and .OneDriveMigrationProgress. Pre-cutover,
        "healthy" means not failed and making measurable progress; at cutover
        (-RequireCompletion) it must have finished.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Object,
        [Parameter(Mandatory)][hashtable]$TestMeta,
        [switch]$RequireCompletion
    )

    $status   = $Object.OneDriveStatus
    $progress = $Object.OneDriveMigrationProgress
    $detail   = "oneDriveStatus=$status; state=$($Object.OneDriveMigrationState); progress=$progress%"
    $bar      = if ($RequireCompletion) { 'Completed' } else { 'Progressing' }

    if ($status -eq 'Failed') {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected $bar -Actual $status -Detail $detail
    }

    if ($RequireCompletion) {
        if ($status -eq 'Completed') {
            return New-MigrationTestResult @TestMeta -Status 'Pass' `
                -Expected $bar -Actual $status -Detail $detail
        }
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected $bar -Actual $status -Detail $detail
    }

    if ($status -eq 'Completed' -or ($null -ne $progress -and $progress -gt 0)) {
        return New-MigrationTestResult @TestMeta -Status 'Pass' `
            -Expected $bar -Actual $status -Detail $detail
    }

    return New-MigrationTestResult @TestMeta -Status 'Warning' `
        -Expected $bar -Actual ($status ?? 'Unknown') `
        -Detail "$detail (no measurable progress yet)"
}
