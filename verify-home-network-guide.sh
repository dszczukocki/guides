#!/bin/bash
# Read-only checks for home-network-macos-guide.md.
# Runs the commands that the Claude Code sandbox blocks, so the guide's claims
# can be checked against real output. Changes nothing. No sudo prompts
# (sudo -n fails at once when no cached credentials exist).
# Output contains local IPs and MAC addresses: it stays in your session.

IF="${1:-en0}"
t() { echo; echo "=== $* ==="; timeout 8 "$@" 2>&1 | head -40; }

t sw_vers
t networksetup -listallhardwareports
t networksetup -listnetworkserviceorder
t ifconfig "$IF"
t ipconfig getifaddr "$IF"
t networksetup -getinfo Wi-Fi
t networksetup -getmacaddress "$IF"
t route -n get default
t route -n get -inet6 default
t scutil --nwi
t ipconfig getpacket "$IF"
t ipconfig getoption "$IF" router
t ipconfig getoption "$IF" server_identifier
t ipconfig getoption "$IF" domain_name_server
t ipconfig getsummary "$IF"
t ipconfig getra "$IF"
t ifconfig "$IF" inet6
t networksetup -getairportpower "$IF"
t networksetup -getairportnetwork "$IF"
t networksetup -listpreferredwirelessnetworks "$IF"
t system_profiler SPAirPortDataType
t scutil --dns
t networksetup -getdnsservers Wi-Fi
t dscacheutil -q host -a name example.com
t dns-sd -G v4v6 example.com
t dig +short TXT o-o.myaddr.l.google.com
t dns-sd -Q o-o.myaddr.l.google.com TXT IN
t scutil --proxy
t systemextensionsctl list
t ls /etc/resolver
t security dump-trust-settings -d
t security dump-trust-settings
t networksetup -getautoproxyurl Wi-Fi
t scutil --get ComputerName
t scutil --get LocalHostName
t scutil --get HostName
t arp -an -i "$IF"
t ndp -an
t dns-sd -B _services._dns-sd._udp local.
t dns-sd -X
t lsof -nP -iTCP -sTCP:LISTEN
t netstat -an -p tcp
t nettop -P -L 1
t /usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate
t /usr/libexec/ApplicationFirewall/socketfilterfw --getallowsigned
t profiles list
t sudo -n profiles list -all
t sudo -n systemsetup -getremotelogin
t sudo -n wdutil info
t sudo -n pfctl -s info
t sudo -n nmap --script broadcast-dhcp-discover -e "$IF"
t sudo -n tcpdump -k -n -c 3 -i pktap,"$IF" "tcp[tcpflags] & tcp-syn != 0"
t traceroute -n -m 4 -w 2 1.1.1.1
t ping -c 3 1.1.1.1
t curl -4 -s https://icanhazip.com
t curl -6 -s https://icanhazip.com
t curl -sS -o /dev/null -w 'dns:%{time_namelookup}s connect:%{time_connect}s tls:%{time_appconnect}s total:%{time_total}s\n' https://example.com
t nc -vz -G 3 1.1.1.1 443
command -v upnpc >/dev/null && t upnpc -l
echo; echo "=== done ==="
