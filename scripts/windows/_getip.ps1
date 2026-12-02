# 输出本机可用的局域网 IPv4（排除 loopback / 链路本地 / ZeroTier 残留网卡）
$candidates = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object {
        $_.IPAddress -notlike '127.*' -and
        $_.IPAddress -notlike '169.254.*' -and
        $_.InterfaceAlias -notlike '*ZeroTier*' -and
        $_.InterfaceAlias -notlike '*Loopback*'
    } |
    Sort-Object -Property @{ Expression = { if ($_.InterfaceAlias -like '*WLAN*' -or $_.InterfaceAlias -like '*以太网*' -or $_.InterfaceAlias -like '*Ethernet*') { 0 } else { 1 } } }

if ($candidates) {
    Write-Output $candidates[0].IPAddress
}
