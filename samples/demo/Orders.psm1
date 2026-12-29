# A small module that is traced with attributes. demo.ps1 sets up where the telemetry goes.

$activitySource = New-ActivitySource -Name 'potel-demo'
$meter = New-Meter -Name 'potel-demo'

# Create each instrument once
$processed = $meter | New-MetricInstrument 'orders.processed' -Type Counter -Description 'Orders by result'
$duration = $meter | New-MetricInstrument 'order.duration' -Type Histogram -Unit 's' -Boundary 0.1, 0.2, 0.3, 0.4, 0.5, 0.75, 1, 2

function Submit-Order {
    [CmdletBinding()]
    [Potel.TraceActivity(Kind = 'Server')]
    param (
        [Parameter(Mandatory)]
        [Potel.ActivityTag('order.id')]
        [int]
        $Id,

        [Parameter(Mandatory)]
        [Potel.ActivityTag('order.items')]
        [string[]]
        $Item,

        # Has no ActivityTag, so it is not recorded
        [Parameter(Mandatory)]
        [string]
        $CardNumber
    )

    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    $result = 'declined'
    try {
        $Item | Test-Stock
        Invoke-Payment -Amount (12.5 * $Item.Count) -CardNumber $CardNumber
        Send-Confirmation -Id $Id
        $result = 'completed'
        Write-OtelEvent 'order.completed' "Order $Id completed" @{ 'order.id' = $Id } -Source 'orders'
    }
    finally {
        $processed | Add-MetricMeasurement 1 -Tags @{ result = $result }
        $duration | Add-MetricMeasurement $timer.Elapsed.TotalSeconds
    }
}

function Test-Stock {
    [CmdletBinding()]
    [Potel.TraceActivity(Name = 'check stock')]
    param (
        [Parameter(Mandatory, ValueFromPipeline)]
        [Potel.ActivityTag('stock.items')]
        [string]
        $Item
    )
    process { Start-Sleep -Milliseconds (Get-Random -Minimum 15 -Maximum 45) }
}

function Invoke-Payment {
    [CmdletBinding()]
    [Potel.TraceActivity(Name = 'take payment')]
    param (
        [Potel.ActivityTag('payment.amount')]
        [double]
        $Amount,

        [string]
        $CardNumber
    )

    # Stands in for a payment service. Add-HttpClientInstrumentation adds a span for the request.
    $null = Invoke-RestMethod -Uri $env:POTEL_DEMO_PAYMENT_URL
    Start-Sleep -Milliseconds (Get-Random -Minimum 60 -Maximum 260)

    if ($CardNumber.EndsWith('0')) {
        Write-OtelEvent 'payment.declined' "Payment of $Amount was declined" @{ amount = $Amount } -Severity Warning -Source 'orders'
        throw 'The card was declined.'
    }
}

function Send-Confirmation {
    [CmdletBinding()]
    [Potel.TraceActivity(Name = 'send confirmation', Kind = 'Producer')]
    param (
        [int]
        $Id
    )

    [System.Diagnostics.Activity]::Current | Add-ActivityEvent "Queued mail for order $Id" | Out-Null
    Start-Sleep -Milliseconds (Get-Random -Minimum 20 -Maximum 60)
}

Export-ModuleMember -Function Submit-Order

# This makes the attributes work. Call it after the functions are defined.
Enable-ActivityAttribute -ActivitySource $activitySource
