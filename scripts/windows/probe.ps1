param(
    [string]$Path = '/',
    [int]$Port = 18080,
    [string]$HostAddr = '127.0.0.1',
    [int]$TimeoutMs = 5000
)

# 用 TcpClient 直连，绕开任何代理设置。
# 注意：不能用 ReadToEnd()（keep-alive 会一直等），只读首行状态。

$client = $null
try {
    $client = New-Object System.Net.Sockets.TcpClient
    $client.NoDelay = $true

    $ar = $client.BeginConnect($HostAddr, $Port, $null, $null)
    if (-not $ar.AsyncWaitHandle.WaitOne($TimeoutMs)) {
        Write-Host "TIMEOUT: connect to ${HostAddr}:${Port}"
        exit 1
    }
    $client.EndConnect($ar)

    $stream = $client.GetStream()
    $stream.ReadTimeout = $TimeoutMs
    $stream.WriteTimeout = $TimeoutMs

    $req = "GET $Path HTTP/1.1`r`nHost: ${HostAddr}:${Port}`r`nConnection: close`r`nUser-Agent: dsh-probe`r`n`r`n"
    $bytes = [Text.Encoding]::ASCII.GetBytes($req)
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Flush()

    # 只读第一行，不读整个 body
    $buf = New-Object byte[] 256
    $n = $stream.Read($buf, 0, $buf.Length)
    if ($n -le 0) {
        Write-Host "EMPTY RESPONSE"
        exit 1
    }

    $firstLine = [Text.Encoding]::ASCII.GetString($buf, 0, $n).Split("`n")[0].Trim()
    Write-Host "STATUS_LINE: $firstLine"

    if ($firstLine -match '^HTTP/1\.[01] (200|302)') {
        exit 0
    } else {
        exit 1
    }
} catch {
    Write-Host "FAILED: $($_.Exception.Message)"
    exit 1
} finally {
    if ($client) { try { $client.Close() } catch {} }
}
