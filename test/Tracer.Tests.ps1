BeforeAll {
    Import-Module $PSScriptRoot/../publish/potel/potel.psd1 -Force
}

Describe 'New-TracePRoviderBuilder' {
    Context 'No Parameters' {
        It 'Returns a new TracerProviderBuilder' -Tag @('unit', 'trace') {
            $result = New-TracerProviderBuilder
            $result.GetType().FullName | Should -Be 'OpenTelemetry.Trace.TracerProviderBuilderBase'
        }
    }
    Context 'ActivityName Parameter' {
        BeforeAll {
            Mock -ModuleName potel Add-TracerSource { return [OpenTelemetry.Sdk]::CreateTracerProviderBuilder().AddSource("TestSource") }
            Mock -ModuleName potel New-ActivitySource { return [System.Diagnostics.ActivitySource]::new("TestSource") }
        }

        It 'Returns a new TracerProviderBuilder' -Tag @('unit', 'trace') {
            $result = New-TracerProviderBuilder -ActivityName "TestSource"
            $result.GetType().FullName | Should -Be 'OpenTelemetry.Trace.TracerProviderBuilderBase'
            Should -Invoke New-ActivitySource -ModuleName potel -Times 1 -ParameterFilter {
                $Name -eq "TestSource"
            }
            Should -Invoke Add-TracerSource -ModuleName potel -Times 1 -ParameterFilter {
                $null -eq $Name
                $null -ne $ActivitySource
            }
        }
    }

    Context 'ActivitySource Prarameter' {
        BeforeAll {
            Mock -ModuleName potel Add-TracerSource { return [OpenTelemetry.Sdk]::CreateTracerProviderBuilder().AddSource("TestSource") }
            Mock -ModuleName potel New-ActivitySource { return [System.Diagnostics.ActivitySource]::new("TestSource") }
        }

        It 'Returns a new TracerProviderBuilder' -Tag @('unit', 'trace') {
            $result = New-TracerProviderBuilder -ActivitySource ([System.Diagnostics.ActivitySource]::new("TestSource"))
            $result.GetType().FullName | Should -Be 'OpenTelemetry.Trace.TracerProviderBuilderBase'
            Should -Invoke New-ActivitySource -ModuleName potel -Times 0
            Should -Invoke Add-TracerSource -ModuleName potel -Times 1 -ParameterFilter {
                $null -eq $Name
                $null -ne $ActivitySource
            }
        }
    }
}

Describe 'New-ActivitySource' {
    It 'Returns a new System.Diagnostics.ActivitySource' -Tag @('unit', 'trace') {
        $result = New-ActivitySource -Name 'TestSource'
        $result.GetType().FullName | Should -be 'System.Diagnostics.ActivitySource'
        $result.Name | Should -Be 'TestSource'
    }
}

Describe 'Add-TracerSource' {
    Context 'Name Parameter' {
        It 'Should accept a string name' -Tag @('unit', 'trace') {
            { New-TracerProviderBuilder | Add-TracerSource -Name "MyActivity" } | Should -Not -Throw
        }
    }

    Context 'ActivitySource Prarameter' {
        It 'Should accept a Diagnostics.ActivitySource' -Tag @('unit', 'trace') {
            { $source = New-ActivitySource -Name "MyActivity"
                New-TracerProviderBuilder | Add-TracerSource -ActivitySource $source } | Should -Not -Throw
        }
    }
}

Describe 'Add-HttpClientInstrumentation' {
    It 'Should find type OpenTelemetry.Instrumentation.Http' -Tag @('unit', 'trace') {
        { New-TracerProviderBuilder -ActivityName "TestSource" | Add-HttpClientInstrumentation } | Should -Not -Throw
    }
}

Describe 'Add-ExporterOtlpTrace' {
    BeforeAll {
        $saved = Get-Item env:OTEL_EXPORTER_OTLP_* -ErrorAction SilentlyContinue
        $saved | Remove-Item

        function Get-Options ($Signal, $Endpoint, $Headers, $Timeout, $Protocol) {
            $options = [OpenTelemetry.Exporter.OtlpExporterOptions]::new()
            [Potel.OtlpOptions]::Create($Signal, $Endpoint, $Headers, $Timeout, $Protocol).Invoke($options)
            $options
        }
    }
    AfterAll {
        $saved | ForEach-Object { Set-Item "env:$($_.Name)" $_.Value }
    }

    It 'Should work with TracerProviderBuilder' -Tag @('unit', 'trace') {
        $result = [OpenTelemetry.Sdk]::CreateTracerProviderBuilder() | Add-ExporterOtlpTrace -Endpoint http://tracer/
        $result.GetType().FullName | Should -be 'OpenTelemetry.Trace.TracerProviderBuilderBase'
    }

    It 'Should work with MeterProviderBuilder' -Tag @('unit', 'metric') {
        $result = [OpenTelemetry.Sdk]::CreateMeterProviderBuilder() | Add-ExporterOtlpTrace -Endpoint http://meter/
        $result.GetType().FullName | Should -be 'OpenTelemetry.Metrics.MeterProviderBuilderBase'
    }

    It "Should not change the environment or affect other exporters" -Tag @("unit", "trace") {
        $null = New-TracerProviderBuilder | Add-ExporterOtlpTrace http://tracer/ -Headers @{ token = "secret" } -Timeout 100 -Protocol "http/protobuf"
        Get-Item env:OTEL_EXPORTER_OTLP_* | Should -BeNullOrEmpty
        (Get-Options metrics http://meter/).Headers | Should -BeNullOrEmpty
    }

    It "Should apply Headers, Timeout and Protocol" -Tag @("unit", "trace") {
        $options = Get-Options traces http://tracer/ "h1=v1,h2=v2" 100 grpc
        $options.Headers | Should -Be "h1=v1,h2=v2"
        $options.TimeoutMilliseconds | Should -Be 100
        $options.Protocol | Should -Be "Grpc"
        $options.Endpoint | Should -Be "http://tracer/"
    }

    It "Should add the signal path once for http/protobuf" -Tag @("unit", "trace") -ForEach @(
        @{ Endpoint = "http://host:4318" }, @{ Endpoint = "http://host:4318/" }, @{ Endpoint = "http://host:4318/v1/traces" }
    ) {
        (Get-Options traces $Endpoint $null $null "http/protobuf").Endpoint | Should -Be "http://host:4318/v1/traces"
    }

    It "Should keep environment settings that are not overridden" -Tag @("unit", "trace") {
        $env:OTEL_EXPORTER_OTLP_HEADERS = "from=env"
        try { (Get-Options traces http://tracer/).Headers | Should -Be "from=env" }
        finally { Remove-Item env:OTEL_EXPORTER_OTLP_HEADERS }
    }

    It 'Should set throw with a negative Timeout parameter' -Tag @('unit', 'trace') {
        { $null = [OpenTelemetry.Sdk]::CreateTracerProviderBuilder() | Add-ExporterOtlpTrace -Endpoint http://tracer/ -Timeout -1 } | Should -Throw
    }

    It 'Should set throw with a bad Protocol parameter' -Tag @('unit', 'trace') {
        { $null = [OpenTelemetry.Sdk]::CreateTracerProviderBuilder() | Add-ExporterOtlpTrace -Endpoint http://tracer/ -Protocol 'magic' } | Should -Throw
    }

    Describe 'Add-ExporterConsole' {

        It 'Should work with TracerProviderBuilder' -Tag @('unit', 'trace') {
            $result = [OpenTelemetry.Sdk]::CreateTracerProviderBuilder() | Add-ExporterConsole
            $result.GetType().FullName | Should -be 'OpenTelemetry.Trace.TracerProviderBuilderBase'
        }

        It 'Should work with MeterProviderBuilder' -Tag @('unit', 'metric') {
            $result = [OpenTelemetry.Sdk]::CreateMeterProviderBuilder() | Add-ExporterConsole
            $result.GetType().FullName | Should -be 'OpenTelemetry.Metrics.MeterProviderBuilderBase'
        }
    }
}

Describe 'Enable-OtelDiagnosticLog' {
    Context 'Create new config file with' {
        BeforeAll {
            Push-Location TestDrive:/
            $cwd = Get-PSDrive -Name TestDrive | Select-Object -ExpandProperty Root
            [System.IO.Directory]::SetCurrentDirectory($cwd)
        }
        AfterAll {
            Pop-Location
            [System.IO.Directory]::SetCurrentDirectory($PWD.Path)
        }

        It 'Should create "OTEL_DIAGNOSTICS.json"' {
            $config = Enable-OtelDiagnosticLog
            $config.FullName | Should -Exist
            $config.FullName | Should -FileContentMatchMultiline '{\r?\n\s+"LogDirectory": "\.\",\r?\n\s+"FileSize": 32768,\r?\n\s+"LogLevel": "Warning"\r?\n}'
        }

        It 'Should set "OTEL_DIAGNOSTICS.json" options' {
            $config = Enable-OtelDiagnosticLog -LogDirectory "./logs" -FileSize 2048 -LogLevel Verbose
            $config.FullName | Should -Exist
            $config.FullName | Should -FileContentMatchMultiline '{\r?\n\s+"LogDirectory": "\.\/logs",\r?\n\s+"FileSize": 2048,\r?\n\s+"LogLevel": "Verbose"\r?\n}'
        }

    }
}

Describe 'Disabled-OtelDiagnosticLog' {
    Context 'Remove existing file' {
        BeforeEach {
            Push-Location TestDrive:/
            $cwd = Get-PSDrive -Name TestDrive | Select-Object -ExpandProperty Root
            [System.IO.Directory]::SetCurrentDirectory($cwd)
            @"
{
    "LogDirectory": ".",
    "FileSize": 32768,
    "LogLevel": "Warning"
}
"@ | Set-Content TestDrive:/OTEL_DIAGNOSTICS.json
        }

        AfterAll {
            Pop-Location
            [System.IO.Directory]::SetCurrentDirectory($PWD.Path)
        }

        It 'Should remove "OTEL_DIAGNOSTICS.json"' {
            Disable-OtelDiagnosticLog

            "TestDrive:/OTEL_DIAGNOSTICS.json" | Should -Not -Exist
        }

    }
}

AfterAll {
    Remove-Module potel
}