# Load all package dlls
. "$PSScriptRoot/internal/Add-PackageTypes.ps1"
Add-PackageTypes -LibsDirectory "$PSScriptRoot/lib"

# Every type shows the same columns, because a table only uses those of the first object
foreach ($type in 'Potel.TraceData', 'Potel.MetricData', 'Potel.EventData') {
    Update-TypeData -TypeName $type -DefaultDisplayPropertySet Timestamp, Signal, Name, Summary -Force
}

