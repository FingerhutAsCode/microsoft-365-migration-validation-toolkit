# =====================================================================
#  TestRegistry.psd1
#  The single source of truth for every validation test.
#  This mirrors the migration test spreadsheet, one entry per test.
#
#  Fields:
#    TestId      Stable key. Format <PHASE>-<NNN>. Never reuse/renumber.
#    Phase       Pre-Cutover | Cutover | Post-Cutover | Hypercare
#    Type        Identity | Exchange | OneDrive | SharePoint | Teams | Device | General
#    ShortName   Human label (matches the spreadsheet).
#    Automation  Auto      -> a script can fully determine pass/fail
#                Active    -> Auto, but performs an ACTION (e.g. sends a test email). Run deliberately.
#                Endpoint  -> client-side state; needs Endpoint Central telemetry or manual confirmation
#                Manual    -> a human ticks the box; recorded via Add-MigrationManualResult
#    System      Which connection the test needs:
#                GraphTarget | GraphSource | ExoTarget | ExoSource | Quest | SharePoint | EndpointCentral | None
#    Function    Name of the implementing function, or $null if not yet written.
#    Enabled     $true = the orchestrator will run it now.
#                Device + Endpoint tests are disabled for now per project decision.
#    Note        Free text for context / why disabled / implementation hints.
#
#  To add a test: drop a new entry here and (if Automation = Auto/Active)
#  create the matching Test-<Name> function under Private/Tests. Nothing
#  in the orchestrator needs to change.
# =====================================================================
@(
    # ---------------- PRE-CUTOVER ----------------
    @{ TestId='PRE-001'; Phase='Pre-Cutover'; Type='Identity';   ShortName='Create Enterprise User';                                  Automation='Auto';     System='GraphTarget';     Function='Test-EnterpriseUserExists';   Enabled=$true;  Note='Target user exists and is enabled.' }
    @{ TestId='PRE-002'; Phase='Pre-Cutover'; Type='Identity';   ShortName='UPN Correct';                                             Automation='Auto';     System='GraphTarget';     Function='Test-UpnCorrect';             Enabled=$true;  Note='Target UPN matches expected target UPN from the mapping.' }
    @{ TestId='PRE-003'; Phase='Pre-Cutover'; Type='Identity';   ShortName='Account Licensed';                                        Automation='Auto';     System='GraphTarget';     Function='Test-AccountLicensed';        Enabled=$true;  Note='Target user has a required SKU assigned.' }
    @{ TestId='PRE-004'; Phase='Pre-Cutover'; Type='QuestODM';   ShortName='User Matched in Quest ODM';                               Automation='Auto';     System='Quest';           Function='Test-UserMatchedInQuest';     Enabled=$true;  Note='Quest ODM shows source object matched/mapped to a target object.' }
    @{ TestId='PRE-005'; Phase='Pre-Cutover'; Type='Identity';   ShortName='Group Membership in Enterprise Tenant Updated';           Automation='Auto';     System='GraphTarget';     Function=$null;                          Enabled=$false; Note='TODO: compare expected group set vs actual memberAfter on target.' }
    @{ TestId='PRE-006'; Phase='Pre-Cutover'; Type='SharePoint'; ShortName='SharePoint Permissions Copied (Guest to Member)';         Automation='Auto';     System='GraphTarget';     Function=$null;                          Enabled=$false; Note='TODO: verify principal upgraded from guest to member on target sites.' }
    @{ TestId='PRE-007'; Phase='Pre-Cutover'; Type='Exchange';   ShortName='Email Flow Target to Source';                             Automation='Active';   System='ExoSource';       Function=$null;                          Enabled=$false; Note='Active test: send + message-trace. Keep off auto-runs.' }
    @{ TestId='PRE-009'; Phase='Pre-Cutover'; Type='Exchange';   ShortName='Mailbox Copy Healthy';                                    Automation='Auto';     System='Quest';           Function='Test-MailboxCopyHealthy';     Enabled=$true;  Note='Reads OdmObject mail migration progress/error counters from ODM.' }
    @{ TestId='PRE-010'; Phase='Pre-Cutover'; Type='OneDrive';   ShortName='OneDrive Copy Healthy';                                   Automation='Auto';     System='Quest';           Function='Test-OneDriveCopyHealthy';    Enabled=$true;  Note='Reads OdmObject OneDrive migration status/progress from ODM.' }
    @{ TestId='PRE-011'; Phase='Pre-Cutover'; Type='Device';     ShortName='ODM Agent Installed';                                     Automation='Endpoint'; System='EndpointCentral'; Function=$null;                          Enabled=$false; Note='Client-side. Deferred until Endpoint Central API scoped.' }
    @{ TestId='PRE-012'; Phase='Pre-Cutover'; Type='Device';     ShortName='In Endpoint Central';                                     Automation='Endpoint'; System='EndpointCentral'; Function=$null;                          Enabled=$false; Note='Client-side. Deferred until Endpoint Central API scoped.' }

    # ---------------- CUTOVER ----------------
    @{ TestId='CUT-001'; Phase='Cutover'; Type='Teams';      ShortName='Teams Status Set';                                            Automation='Auto';     System='GraphTarget';     Function=$null;                          Enabled=$false; Note='TODO: verify presence / migration state.' }
    @{ TestId='CUT-002'; Phase='Cutover'; Type='Exchange';   ShortName='Final Mailbox Copy Healthy';                                  Automation='Auto';     System='Quest';           Function='Test-FinalMailboxCopyHealthy'; Enabled=$true; Note='Same logic as PRE-009, final-pass threshold (migration must be Completed).' }
    @{ TestId='CUT-003'; Phase='Cutover'; Type='Exchange';   ShortName='Internal Email Flow Source to Enterprise';                    Automation='Active';   System='ExoTarget';       Function=$null;                          Enabled=$false; Note='Active test: send + message-trace.' }
    @{ TestId='CUT-004'; Phase='Cutover'; Type='Exchange';   ShortName='Teams Meetings Updated';                                      Automation='Auto';     System='Quest';           Function='Test-TeamsMeetingsUpdated';   Enabled=$true;  Note='Per-user Meeting Link Migration task linked + Completed in ODM.' }
    @{ TestId='CUT-005'; Phase='Cutover'; Type='Exchange';   ShortName='Desktop Outlook Profile mapped to Enterprise Mailbox';        Automation='Endpoint'; System='EndpointCentral'; Function=$null;                          Enabled=$false; Note='Client-side. Manual/endpoint only.' }
    @{ TestId='CUT-006'; Phase='Cutover'; Type='Exchange';   ShortName='Outlook Mobile mapped to Enterprise Mailbox';                 Automation='Endpoint'; System='EndpointCentral'; Function=$null;                          Enabled=$false; Note='Client-side. Manual/endpoint only.' }
    @{ TestId='CUT-007'; Phase='Cutover'; Type='OneDrive';   ShortName='Final OneDrive Sync Healthy';                                 Automation='Auto';     System='Quest';           Function='Test-FinalOneDriveSyncHealthy'; Enabled=$true; Note='Same logic as PRE-010, final-pass threshold (migration must be Completed).' }
    @{ TestId='CUT-008'; Phase='Cutover'; Type='OneDrive';   ShortName='OneDrive Desktop App Configured';                             Automation='Endpoint'; System='EndpointCentral'; Function=$null;                          Enabled=$false; Note='Client-side. Manual/endpoint only.' }
    @{ TestId='CUT-009'; Phase='Cutover'; Type='SharePoint'; ShortName='Enterprise Guest User has Source User Permissions';           Automation='Auto';     System='GraphTarget';     Function=$null;                          Enabled=$false; Note='TODO: verify guest principal permissions on target.' }
    @{ TestId='CUT-010'; Phase='Cutover'; Type='Teams';      ShortName='Teams mapped to Enterprise User';                             Automation='Auto';     System='Quest';           Function='Test-TeamsMappedToEnterpriseUser'; Enabled=$true; Note='Per-user Group Membership Migration task linked + Completed in ODM.' }
    @{ TestId='CUT-011'; Phase='Cutover'; Type='Identity';   ShortName='Windows Hello';                                               Automation='Endpoint'; System='EndpointCentral'; Function=$null;                          Enabled=$false; Note='Client-side. Manual/endpoint only.' }
    @{ TestId='CUT-012'; Phase='Cutover'; Type='Identity';   ShortName='SamAccountName Updated';                                      Automation='Auto';     System='GraphTarget';     Function=$null;                          Enabled=$false; Note='TODO: on-prem AD attr; OdmAd cmdlets or Graph onPremisesSamAccountName.' }
    @{ TestId='CUT-013'; Phase='Cutover'; Type='Teams';      ShortName='Teams on Mobile using Source User';                           Automation='Endpoint'; System='EndpointCentral'; Function=$null;                          Enabled=$false; Note='Client-side. Manual/endpoint only.' }

    # ---------------- POST-CUTOVER ----------------
    @{ TestId='POST-001'; Phase='Post-Cutover'; Type='Identity'; ShortName='Source Guest Account in Enterprise Tenant hidden from GAL'; Automation='Auto';   System='ExoTarget';   Function=$null;                          Enabled=$false; Note='TODO: HiddenFromAddressListsEnabled on the guest mail object (target).' }
    @{ TestId='POST-002'; Phase='Post-Cutover'; Type='Identity'; ShortName='No Lingering Accounts';                                    Automation='Auto';     System='GraphTarget'; Function=$null;                          Enabled=$false; Note='TODO: confirm no duplicate/stale objects left behind.' }
    @{ TestId='POST-003'; Phase='Post-Cutover'; Type='Exchange'; ShortName='Hidden from Source GAL';                                   Automation='Auto';     System='ExoSource';   Function='Test-HiddenFromSourceGal';     Enabled=$true;  Note='Source mailbox HiddenFromAddressListsEnabled = $true.' }
    @{ TestId='POST-004'; Phase='Post-Cutover'; Type='Exchange'; ShortName='Final Mailbox Size Healthy';                              Automation='Auto';     System='ExoTarget';   Function=$null;                          Enabled=$false; Note='TODO: compare target mailbox size vs source baseline within tolerance.' }
    @{ TestId='POST-005'; Phase='Post-Cutover'; Type='Exchange'; ShortName='Enterprise User Visible in Enterprise GAL';               Automation='Auto';     System='ExoTarget';   Function='Test-VisibleInEnterpriseGal';  Enabled=$true;  Note='Target mailbox HiddenFromAddressListsEnabled = $false (mirror of POST-003).' }
    @{ TestId='POST-006'; Phase='Post-Cutover'; Type='Exchange'; ShortName='Litigation Hold Configured';                              Automation='Auto';     System='ExoTarget';   Function='Test-LitigationHoldConfigured'; Enabled=$true; Note='Target mailbox LitigationHoldEnabled = $true.' }
    @{ TestId='POST-007'; Phase='Post-Cutover'; Type='Identity'; ShortName='Enterprise to Source User Sync';                          Automation='Auto';     System='GraphTarget'; Function=$null;                          Enabled=$false; Note='TODO: confirm writeback / coexistence sync direction.' }
    @{ TestId='POST-008'; Phase='Post-Cutover'; Type='Exchange'; ShortName='Enterprise User visible in Source GAL';                   Automation='Auto';     System='ExoSource';   Function=$null;                          Enabled=$false; Note='TODO: mail contact/guest visible in source GAL.' }
    @{ TestId='POST-009'; Phase='Post-Cutover'; Type='OneDrive'; ShortName='Source OneDrive Read-Only';                               Automation='Auto';     System='GraphSource'; Function=$null;                          Enabled=$false; Note='TODO: verify source OneDrive set read-only / locked.' }
    @{ TestId='POST-010'; Phase='Post-Cutover'; Type='Exchange'; ShortName='Calendar Booking Disabled on Source';                     Automation='Auto';     System='ExoSource';   Function=$null;                          Enabled=$false; Note='TODO: calendar processing on source mailbox.' }
    @{ TestId='POST-011'; Phase='Post-Cutover'; Type='Exchange'; ShortName='Calendar Booking Enabled on Enterprise';                  Automation='Auto';     System='ExoTarget';   Function=$null;                          Enabled=$false; Note='TODO: calendar processing on target mailbox.' }

    # ---------------- HYPERCARE ----------------
    @{ TestId='HYP-001'; Phase='Hypercare'; Type='General'; ShortName='No Open Issues';                                               Automation='Manual';   System='None';        Function=$null;                          Enabled=$true;  Note='Recorded manually via Add-MigrationManualResult.' }
)
