param(
    [Parameter(Mandatory = $true)]
    [string]$Url,
    [string]$PingHost,
    [int]$PingCount = 20,
    [int]$RequestCount = 10,
    [string]$UploadUrl,
    [int]$UploadBytes = 1048576,
    [switch]$RunLoadTest,
    [string]$OutputPath
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Net.Http
$uri = [Uri]$Url
if (-not $PingHost) {
    $PingHost = $uri.DnsSafeHost
}
if ($PingCount -lt 1 -or $RequestCount -lt 1) {
    throw 'PingCount y RequestCount deben ser mayores que cero.'
}
if ($UploadUrl -and $UploadBytes -lt 1) {
    throw 'UploadBytes debe ser mayor que cero.'
}

$handler = New-Object System.Net.Http.HttpClientHandler
$client = New-Object System.Net.Http.HttpClient($handler)
$client.Timeout = [TimeSpan]::FromSeconds(30)
$measurements = [ordered]@{
    url = $uri.AbsoluteUri
    pingHost = $PingHost
    startedAt = [DateTime]::UtcNow.ToString('o')
    clientMachine = $env:COMPUTERNAME
    operatingSystem = [Environment]::OSVersion.VersionString
    powershellVersion = $PSVersionTable.PSVersion.ToString()
    ping = @()
    requests = @()
    downloads = @()
    uploads = @()
    load = @()
}

try {
    $ping = New-Object System.Net.NetworkInformation.Ping
    try {
        for ($index = 1; $index -le $PingCount; $index++) {
            try {
                $reply = $ping.Send($PingHost, 3000)
                $measurements.ping += [pscustomobject]@{
                    sequence = $index
                    status = $reply.Status.ToString()
                    milliseconds = if ($reply.Status -eq 'Success') { $reply.RoundtripTime } else { $null }
                }
            }
            catch {
                $measurements.ping += [pscustomobject]@{
                    sequence = $index
                    status = 'Error'
                    milliseconds = $null
                    error = $_.Exception.Message
                }
            }
        }
    }
    finally {
        $ping.Dispose()
    }

    $pingSuccesses = @($measurements.ping | Where-Object { $null -ne $_.milliseconds })
    $pingTimes = @($pingSuccesses | ForEach-Object { [double]$_.milliseconds })
    $pingLoss = (($PingCount - $pingSuccesses.Count) / $PingCount) * 100
    $pingAverage = if ($pingTimes.Count) {
        ($pingTimes | Measure-Object -Average).Average
    } else { $null }
    $pingStandardDeviation = if ($pingTimes.Count) {
        $squaredDifferences = @($pingTimes | ForEach-Object { [Math]::Pow($_ - $pingAverage, 2) })
        [Math]::Sqrt(($squaredDifferences | Measure-Object -Average).Average)
    } else { $null }
    $measurements.pingSummary = [ordered]@{
        sent = $PingCount
        received = $pingSuccesses.Count
        packetLossPercent = [Math]::Round($pingLoss, 2)
        minimumMs = if ($pingTimes.Count) { ($pingTimes | Measure-Object -Minimum).Minimum } else { $null }
        averageMs = if ($null -ne $pingAverage) { [Math]::Round($pingAverage, 2) } else { $null }
        maximumMs = if ($pingTimes.Count) { ($pingTimes | Measure-Object -Maximum).Maximum } else { $null }
        standardDeviationMs = if ($null -ne $pingStandardDeviation) { [Math]::Round($pingStandardDeviation, 2) } else { $null }
        note = 'ICMP latency is not HTTP latency. Firewalls may block ICMP.'
    }

    for ($index = 1; $index -le $RequestCount; $index++) {
        $watch = [Diagnostics.Stopwatch]::StartNew()
        $response = $null
        try {
            $response = $client.GetAsync($uri).GetAwaiter().GetResult()
            $body = $response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
            $watch.Stop()
            $measurements.requests += [pscustomobject]@{
                sequence = $index
                statusCode = [int]$response.StatusCode
                elapsedMs = $watch.Elapsed.TotalMilliseconds
                responseBytes = $body.Length
                successful = $response.IsSuccessStatusCode
            }
        }
        catch {
            $watch.Stop()
            $measurements.requests += [pscustomobject]@{
                sequence = $index
                statusCode = $null
                elapsedMs = $watch.Elapsed.TotalMilliseconds
                responseBytes = 0
                successful = $false
                error = $_.Exception.GetBaseException().Message
            }
        }
        finally {
            if ($response) { $response.Dispose() }
        }
    }

    $requestTimes = @($measurements.requests | ForEach-Object { [double]$_.elapsedMs })
    $measurements.requestSummary = [ordered]@{
        count = $requestTimes.Count
        successful = @($measurements.requests | Where-Object { $_.successful }).Count
        failed = @($measurements.requests | Where-Object { -not $_.successful }).Count
        averageMs = if ($requestTimes.Count) { [Math]::Round(($requestTimes | Measure-Object -Average).Average, 2) } else { $null }
        minimumMs = if ($requestTimes.Count) { ($requestTimes | Measure-Object -Minimum).Minimum } else { $null }
        maximumMs = if ($requestTimes.Count) { ($requestTimes | Measure-Object -Maximum).Maximum } else { $null }
        p95Ms = if ($requestTimes.Count) {
            $sorted = @($requestTimes | Sort-Object)
            $sorted[[Math]::Max(0, [Math]::Ceiling(0.95 * $sorted.Count) - 1)]
        } else { $null }
        totalResponseBytes = ($measurements.requests | Measure-Object -Property responseBytes -Sum).Sum
    }

    for ($index = 1; $index -le 3; $index++) {
        $watch = [Diagnostics.Stopwatch]::StartNew()
        $response = $null
        try {
            $response = $client.GetAsync($uri).GetAwaiter().GetResult()
            $body = $response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
            $watch.Stop()
            $rateMbps = if ($watch.Elapsed.TotalSeconds -gt 0) {
                ($body.Length * 8) / $watch.Elapsed.TotalSeconds / 1000000
            } else { 0 }
            $measurements.downloads += [pscustomobject]@{
                sequence = $index
                statusCode = [int]$response.StatusCode
                elapsedSeconds = [Math]::Round($watch.Elapsed.TotalSeconds, 6)
                bytes = $body.Length
                megabitsPerSecond = [Math]::Round($rateMbps, 4)
            }
        }
        catch {
            $watch.Stop()
            $measurements.downloads += [pscustomobject]@{
                sequence = $index
                elapsedSeconds = [Math]::Round($watch.Elapsed.TotalSeconds, 6)
                bytes = 0
                megabitsPerSecond = 0
                error = $_.Exception.GetBaseException().Message
            }
        }
        finally {
            if ($response) { $response.Dispose() }
        }
    }

    if ($UploadUrl) {
        $uploadUri = [Uri]$UploadUrl
        $payload = New-Object byte[] $UploadBytes
        $random = New-Object System.Random
        $random.NextBytes($payload)
        for ($index = 1; $index -le 3; $index++) {
            $content = New-Object System.Net.Http.ByteArrayContent(,$payload)
            $watch = [Diagnostics.Stopwatch]::StartNew()
            $response = $null
            try {
                $response = $client.PostAsync($uploadUri, $content).GetAwaiter().GetResult()
                $watch.Stop()
                $rateMbps = if ($watch.Elapsed.TotalSeconds -gt 0) {
                    ($payload.Length * 8) / $watch.Elapsed.TotalSeconds / 1000000
                } else { 0 }
                $measurements.uploads += [pscustomobject]@{
                    sequence = $index
                    statusCode = [int]$response.StatusCode
                    elapsedSeconds = [Math]::Round($watch.Elapsed.TotalSeconds, 6)
                    bytesSent = $payload.Length
                    megabitsPerSecond = [Math]::Round($rateMbps, 4)
                }
            }
            catch {
                $watch.Stop()
                $measurements.uploads += [pscustomobject]@{
                    sequence = $index
                    elapsedSeconds = [Math]::Round($watch.Elapsed.TotalSeconds, 6)
                    bytesSent = $payload.Length
                    error = $_.Exception.GetBaseException().Message
                }
            }
            finally {
                $content.Dispose()
                if ($response) { $response.Dispose() }
            }
        }
    }

    if ($RunLoadTest) {
        foreach ($concurrency in @(1, 5, 10)) {
            $scenario = @()
            $completed = 0
            while ($completed -lt 20) {
                $batchSize = [Math]::Min($concurrency, 20 - $completed)
                $watches = @()
                $tasks = @()
                for ($index = 0; $index -lt $batchSize; $index++) {
                    $watch = [Diagnostics.Stopwatch]::StartNew()
                    $watches += $watch
                    $tasks += $client.GetAsync($uri)
                }
                try {
                    [System.Threading.Tasks.Task]::WhenAll([System.Threading.Tasks.Task[]]$tasks).GetAwaiter().GetResult()
                }
                catch {
                    # Individual task results are captured below where available.
                }
                for ($index = 0; $index -lt $tasks.Count; $index++) {
                    $response = $null
                    try {
                        $response = $tasks[$index].GetAwaiter().GetResult()
                        $body = $response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
                        $watches[$index].Stop()
                        $scenario += [pscustomobject]@{
                            statusCode = [int]$response.StatusCode
                            elapsedMs = $watches[$index].Elapsed.TotalMilliseconds
                            responseBytes = $body.Length
                            successful = $response.IsSuccessStatusCode
                        }
                    }
                    catch {
                        $watches[$index].Stop()
                        $scenario += [pscustomobject]@{
                            statusCode = $null
                            elapsedMs = $watches[$index].Elapsed.TotalMilliseconds
                            responseBytes = 0
                            successful = $false
                            error = $_.Exception.GetBaseException().Message
                        }
                    }
                    finally {
                        if ($response) { $response.Dispose() }
                    }
                }
                $completed += $batchSize
            }
            $scenarioTimes = @($scenario | ForEach-Object { [double]$_.elapsedMs } | Sort-Object)
            $measurements.load += [pscustomobject]@{
                concurrentUsers = $concurrency
                requestCount = $scenario.Count
                successful = @($scenario | Where-Object { $_.successful }).Count
                failed = @($scenario | Where-Object { -not $_.successful }).Count
                averageMs = [Math]::Round(($scenarioTimes | Measure-Object -Average).Average, 2)
                p95Ms = $scenarioTimes[[Math]::Max(0, [Math]::Ceiling(0.95 * $scenarioTimes.Count) - 1)]
                minimumMs = ($scenarioTimes | Measure-Object -Minimum).Minimum
                maximumMs = ($scenarioTimes | Measure-Object -Maximum).Maximum
            }
        }
    }
}
finally {
    $client.Dispose()
    $handler.Dispose()
}

$measurements.completedAt = [DateTime]::UtcNow.ToString('o')
if (-not $OutputPath) {
    $OutputPath = Join-Path (Get-Location) ("white_box_metrics_{0}.json" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
}
$measurements | ConvertTo-Json -Depth 8 | Set-Content -Path $OutputPath -Encoding UTF8
Write-Output "Métricas guardadas en: $OutputPath"
Write-Output ("HTTP: {0}/{1} correctas, promedio {2} ms; ICMP: {3}% pérdida." -f `
    $measurements.requestSummary.successful, $measurements.requestSummary.count, `
    $measurements.requestSummary.averageMs, $measurements.pingSummary.packetLossPercent)
if ($RunLoadTest) {
    $measurements.load | Format-Table concurrentUsers, requestCount, successful, failed, averageMs, p95Ms
}
