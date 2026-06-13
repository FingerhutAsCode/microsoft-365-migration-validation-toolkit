# Modules the Function app installs automatically (managedDependency = enabled in host.json).
# Graph is called via REST, so no Graph module is needed here.
# OdmApi is not on the managed feed in all regions - if a Quest test runs in the Function,
# bundle the OdmApi module under a local Modules\ folder and it will load from there.
@{
    'ExchangeOnlineManagement' = '3.*'
}
