# Your Home Network from Your Mac — A Practical Guide (Administration & Security)

> **Goal:** Use the Mac in front of you to discover, understand, manage, and secure your home network. All commands in this guide are for macOS (Terminal, `bash` or `zsh`).
>
> **Who this guide is for:** advanced users. You know what an IP address, a subnet mask, and a router are. If not, read the [Networking & Addressing guide](networking-addressing-guide.md) first (§1–§4, §6, and §7).
>
> **How to use this guide:**
> 1. Read one section.
> 2. Run the commands on your own Mac and your own network.
> 3. Write the results in your network notebook (§1.3).
> 4. Do the exercises in §11. Check your answers in the Answer Key.
>
> Written for macOS 27 (Darwin 27). Commands and flags are checked against the macOS 27 man pages and help output. Sample outputs are shortened examples; your values are different. Most commands also work on macOS 13–26. Version differences are marked.

---

## Table of Contents

- [0. Before You Start](#0-before-you-start)
  - [0.1 Rules](#01-rules)
  - [0.2 Your interface name](#02-your-interface-name)
  - [0.3 Optional tools](#03-optional-tools)
- [1. The Map of a Home Network](#1-the-map-of-a-home-network)
  - [1.1 One box, many functions](#11-one-box-many-functions)
  - [1.2 Typical home setups](#12-typical-home-setups)
  - [1.3 Your network notebook](#13-your-network-notebook)
- [2. Your Mac's Network Identity](#2-your-macs-network-identity)
  - [2.1 Interfaces](#21-interfaces)
  - [2.2 Which interface and gateway does traffic use?](#22-which-interface-and-gateway-does-traffic-use)
  - [2.3 What DHCP gave you](#23-what-dhcp-gave-you)
  - [2.4 Static address or DHCP reservation?](#24-static-address-or-dhcp-reservation)
  - [2.5 IPv6 on your Mac](#25-ipv6-on-your-mac)
- [3. Wi-Fi from the Mac](#3-wi-fi-from-the-mac)
  - [3.1 The fastest method: Option-click](#31-the-fastest-method-option-click)
  - [3.2 Signal quality](#32-signal-quality)
  - [3.3 Wi-Fi security modes](#33-wi-fi-security-modes)
  - [3.4 Private Wi-Fi Address (random MAC)](#34-private-wi-fi-address-random-mac)
  - [3.5 More Wi-Fi tools](#35-more-wi-fi-tools)
  - [3.6 Known networks — a security check](#36-known-networks--a-security-check)
- [4. DNS on the Mac](#4-dns-on-the-mac)
  - [4.1 Which DNS servers does the Mac use?](#41-which-dns-servers-does-the-mac-use)
  - [4.2 Pitfall: `dig` and `nslookup` do not use the macOS resolver](#42-pitfall-dig-and-nslookup-do-not-use-the-macos-resolver)
  - [4.3 Flush the DNS cache](#43-flush-the-dns-cache)
  - [4.4 Which resolver does the internet see?](#44-which-resolver-does-the-internet-see)
  - [4.5 Encrypted DNS and who controls DNS](#45-encrypted-dns-and-who-controls-dns)
  - [4.6 Proxies, profiles, and certificates — an interception check](#46-proxies-profiles-and-certificates--an-interception-check)
  - [4.7 Local names: `.local`, `.lan`, and `home.arpa`](#47-local-names-local-lan-and-homearpa)
- [5. Discover the Devices on Your Network](#5-discover-the-devices-on-your-network)
  - [5.1 Source 1: the router client list (best source)](#51-source-1-the-router-client-list-best-source)
  - [5.2 Source 2: the ARP and NDP caches](#52-source-2-the-arp-and-ndp-caches)
  - [5.3 Source 3: active discovery](#53-source-3-active-discovery)
  - [5.4 Source 4: Bonjour (mDNS) services](#54-source-4-bonjour-mdns-services)
  - [5.5 Identify unknown devices](#55-identify-unknown-devices)
  - [5.6 Make an inventory](#56-make-an-inventory)
- [6. Router Administration](#6-router-administration)
  - [6.1 Get to the admin page](#61-get-to-the-admin-page)
  - [6.2 Router checklist](#62-router-checklist)
  - [6.3 Choose your LAN subnet](#63-choose-your-lan-subnet)
  - [6.4 Detect double NAT and CGNAT](#64-detect-double-nat-and-cgnat)
  - [6.5 Find a rogue DHCP server](#65-find-a-rogue-dhcp-server)
  - [6.6 UPnP and NAT-PMP/PCP](#66-upnp-and-nat-pmppcp)
- [7. What Your Mac Exposes](#7-what-your-mac-exposes)
  - [7.1 Listening ports](#71-listening-ports)
  - [7.2 Sharing services: check all of them](#72-sharing-services-check-all-of-them)
  - [7.3 Development servers: bind to localhost](#73-development-servers-bind-to-localhost)
  - [7.4 Active connections](#74-active-connections)
  - [7.5 The macOS application firewall](#75-the-macos-application-firewall)
  - [7.6 Test your Mac from another device](#76-test-your-mac-from-another-device)
- [8. Troubleshooting, Layer by Layer](#8-troubleshooting-layer-by-layer)
  - [8.1 The method](#81-the-method)
  - [8.2 Address `169.254.x.x` (no DHCP)](#82-address-169254xx-no-dhcp)
  - [8.3 Ping, traceroute, and mtr](#83-ping-traceroute-and-mtr)
  - [8.4 Speed and responsiveness](#84-speed-and-responsiveness)
  - [8.5 Application-level tests](#85-application-level-tests)
  - [8.6 Packet capture](#86-packet-capture)
- [9. Your Network from the Outside](#9-your-network-from-the-outside)
  - [9.1 Your public addresses](#91-your-public-addresses)
  - [9.2 Port forwards and exposed services](#92-port-forwards-and-exposed-services)
  - [9.3 Test from outside](#93-test-from-outside)
  - [9.4 IPv6 exposure](#94-ipv6-exposure)
- [10. Security Hardening Plan](#10-security-hardening-plan)
  - [10.1 Threats on a home network (most likely first)](#101-threats-on-a-home-network-most-likely-first)
  - [10.2 Segmentation: keep untrusted devices separate](#102-segmentation-keep-untrusted-devices-separate)
  - [10.3 DNS filtering for the whole network](#103-dns-filtering-for-the-whole-network)
  - [10.4 Remote access to your home](#104-remote-access-to-your-home)
  - [10.5 Your Mac on other networks](#105-your-mac-on-other-networks)
  - [10.6 Checklists](#106-checklists)
- [11. Exercises](#11-exercises)
  - [11.1 Labs on your own network](#111-labs-on-your-own-network)
  - [11.2 Interpretation problems](#112-interpretation-problems)
- [12. Quick-Reference Cheat Sheet](#12-quick-reference-cheat-sheet)
- [Answer Key](#answer-key)

---

## 0. Before You Start

### 0.1 Rules

1. **Scan and test only networks that you own or that you have written permission to test.** Scans of other networks can be illegal. On a work network, a scan can break company policy and set off alarms.
2. **Start with read-only commands.** This guide marks each command block:
   - `[read-only]` — the command shows information. It changes nothing.
   - `[changes settings]` — the command changes a setting. Read the note before you run it.
3. **Write down the current setting before you change it.** Then you can go back.
4. **Do router changes from a wired connection when possible.** If you change a Wi-Fi setting over Wi-Fi, you can lose the connection in the middle of the change.

### 0.2 Your interface name

Most commands need the name of the network interface (the BSD device name), for example `en0`.

- On a MacBook, `en0` is usually Wi-Fi.
- On a Mac with an Ethernet port (iMac, Mac mini, Mac Studio, Mac Pro), `en0` is usually Ethernet and `en1` is usually Wi-Fi.
- USB and Thunderbolt Ethernet adapters get higher numbers (`en5`, `en7`, ...).

Find your names:

```bash
# [read-only]
networksetup -listallhardwareports
```

Example output:
```
Hardware Port: Wi-Fi
Device: en0
Ethernet Address: 3c:22:fb:12:34:56

Hardware Port: Thunderbolt Bridge
Device: bridge0
Ethernet Address: 36:aa:9f:00:11:22
```

The guide uses `en0` for Wi-Fi. Replace it with your device name.

Some `networksetup` commands need the **service name** (`Wi-Fi`, `Ethernet`, `USB 10/100/1000 LAN`), not the device name. List the service names:

```bash
# [read-only]
networksetup -listnetworkserviceorder
```

### 0.3 Optional tools

macOS includes most of the tools in this guide. Some tasks are easier with these free tools from [Homebrew](https://brew.sh):

| Tool | Install | Use in this guide |
|------|---------|-------------------|
| nmap | `brew install nmap` | Find devices and open ports (§5, §7, §9) |
| arp-scan | `brew install arp-scan` | Fast device discovery on the local subnet (§5) |
| mtr | `brew install mtr` | Continuous traceroute (§8) |
| iperf3 | `brew install iperf3` | Measure LAN and Wi-Fi throughput (§8) |
| miniupnpc | `brew install miniupnpc` | Show UPnP port mappings on the router (§9) |
| Wireshark | `brew install --cask wireshark` | Look at packet captures (§8) |

**Pitfall — `sudo` and Homebrew:** Some tools need root. Without `sudo`, `mtr` fails with `mtr-packet: Failure to open IPv4 sockets: Permission denied`. If `sudo mtr` gives "command not found", use the full path: `sudo "$(brew --prefix)/sbin/mtr"`.

**Pitfall — third-party terminal apps:** Since macOS 15, apps need **Local Network** permission to connect to devices on your LAN. If a command works in Terminal but gives "No route to host" for LAN addresses in iTerm2 or in the VS Code terminal, turn on that app in **System Settings → Privacy & Security → Local Network**. Commands that run as root (`sudo nmap`) are not affected. This explains why one command works and another one fails in the same window.

---

## 1. The Map of a Home Network

### 1.1 One box, many functions

The "router" from your ISP is usually five or six devices in one box:

```
 Internet
    │
 [ONT / cable modem / DSL modem]   ← converts fiber/cable/DSL to Ethernet
    │  WAN (public IP, or CGNAT IP 100.64.x.x, or private IP if double NAT)
 [Router]  ── NAT + firewall + DHCP server + DNS forwarder
    │  LAN (for example 192.168.1.0/24)
 [Switch] ── wired devices (NAS, TV, desktop)
    │
 [Wi-Fi access point(s) / mesh nodes] ── laptops, phones, IoT devices
```

| Function | What it does | Where you see it from the Mac |
|----------|--------------|-------------------------------|
| Modem / ONT | Connects to the ISP line | Not visible. Sometimes a status page at `192.168.100.1` (cable) |
| Router + NAT | Forwards packets between LAN and WAN; translates private to public addresses | Default gateway (§2.2) |
| Firewall | Blocks unrequested inbound traffic | Test from outside (§9) |
| DHCP server | Gives addresses, gateway, and DNS server to devices | DHCP packet (§2.3) |
| DNS forwarder | Answers DNS queries; often forwards to the ISP | `scutil --dns` (§4) |
| Switch | Connects wired devices | Not visible (it works at Layer 2) |
| Access point | Connects Wi-Fi devices to the LAN | BSSID, channel (§3) |

**Why this is important:** a problem or a setting is always in one of these functions. "The internet is down" can be a Wi-Fi problem, a DHCP problem, a DNS problem, or an ISP problem. §8 shows how to find which one.

### 1.2 Typical home setups

| Setup | Description | Typical problem |
|-------|-------------|-----------------|
| ISP router only | One box does everything | Slow firmware updates, limited settings |
| ISP router + own router | Your router behind the ISP router | **Double NAT** (§6.4) |
| ISP router in bridge mode + own router | ISP box is only a modem | Best control. Some ISPs do not permit bridge mode |
| Mesh system (eero, Deco, Google/Nest, Orbi, ...) | Several nodes, one network name | Often managed only with a phone app and a cloud account |
| Prosumer (UniFi, OPNsense, OpenWrt, MikroTik) | Separate router, switches, and access points | More work; full control (VLANs, logs, IDS) |

### 1.3 Your network notebook

Make a note (a text file is sufficient). Fill in this table while you read the guide:

| Item | Value | Command / source | § |
|------|-------|------------------|---|
| Mac Wi-Fi device | | `networksetup -listallhardwareports` | 0.2 |
| Mac IPv4 address / mask | | `ifconfig en0` | 2.1 |
| Default gateway | | `route -n get default` | 2.2 |
| DHCP server and lease time | | `ipconfig getpacket en0` | 2.3 |
| IPv6 available? | | `ifconfig en0 inet6` | 2.5 |
| DNS servers | | `scutil --dns` | 4.1 |
| Wi-Fi band, channel, security | | Option-click the Wi-Fi icon | 3.1 |
| Router admin URL and model | | Router label, gateway IP | 6.1 |
| Router firmware version | | Router admin page | 6.2 |
| Router WAN address | | Router admin page | 6.4 |
| Public IPv4 / IPv6 address | | `curl -4 https://icanhazip.com` | 9.1 |
| CGNAT or double NAT? | | Compare WAN and public address | 6.4, 9.1 |
| Number of devices | | Router client list, `nmap -sn` | 5 |

---

## 2. Your Mac's Network Identity

### 2.1 Interfaces

```bash
# [read-only]
ifconfig en0                 # one interface
ifconfig -a                  # all interfaces
ipconfig getifaddr en0       # only the IPv4 address
networksetup -getinfo Wi-Fi  # address, mask, router, configuration method (DHCP/manual)
```

Example `ifconfig en0`:
```
en0: flags=8863<UP,BROADCAST,SMART,RUNNING,SIMPLEX,MULTICAST> mtu 1500
	ether 3c:22:fb:12:34:56
	inet6 fe80::1063:2a9e:278a:fc29%en0 prefixlen 64 secured scopeid 0xe
	inet 192.168.1.23 netmask 0xffffff00 broadcast 192.168.1.255
	status: active
```

| Field | Meaning |
|-------|---------|
| `UP`, `RUNNING` | The interface is on and the link is up |
| `ether` | The MAC address that the interface **uses now**. With Private Wi-Fi Address, this is not the hardware address (§3.4) |
| `inet` | IPv4 address |
| `netmask 0xffffff00` | The mask in hex. `ff` = 255, thus `0xffffff00` = `255.255.255.0` = /24 |
| `inet6 fe80::...%en0` | IPv6 link-local address. `%en0` is the zone: the address is valid only on `en0` |
| `secured` | IPv6 address that is cryptographically generated and stable on this network (RFC 7217 style). It does not contain the MAC address |
| `status: active` | Link is up |

**`ifconfig -a` shows many interfaces. Most are normal:**

| Name | What it is |
|------|------------|
| `lo0` | Loopback (`127.0.0.1`, `::1`) |
| `en0`, `en1`, ... | Ethernet and Wi-Fi |
| `awdl0` | Apple Wireless Direct Link: AirDrop, AirPlay to nearby devices, Sidecar |
| `llw0` | Low-latency WLAN, used together with AWDL |
| `utun0`, `utun1`, ... | Tunnels. macOS makes some for system services (for example iCloud features). A VPN adds one more |
| `bridge0` | Thunderbolt Bridge (Mac-to-Mac cable) |
| `bridge100`, `bridge101` | Internet Sharing, or virtual machines (UTM, Parallels, Docker Desktop, `container`) |
| `ap1` | Access point interface for Internet Sharing over Wi-Fi |
| `nan0` | Wi-Fi Aware (NAN), macOS 26 and later |
| `vmenet0`, `vmenet1`, ... | Virtual machine network interfaces (Virtualization framework) |
| `anpi0`, `gif0`, `stf0` | Internal or legacy interfaces. Usually inactive |

**Pitfall:** Do not count the `utun` interfaces to find out if a VPN is on. macOS makes several `utun` interfaces itself. Look at the default route (§2.2).

### 2.2 Which interface and gateway does traffic use?

```bash
# [read-only]
route -n get default          # the IPv4 default route
route -n get 1.1.1.1          # the route to one destination
route -n get -inet6 default   # the IPv6 default route
netstat -rn -f inet           # the full IPv4 routing table
scutil --nwi                  # the active interfaces, in priority order
```

Example `route -n get default`:
```
   route to: default
destination: default
       mask: default
    gateway: 192.168.1.1
  interface: en0
      flags: <UP,GATEWAY,DONE,STATIC,PRCLONING,GLOBAL>
```

`gateway` is your router. `interface` is the interface that carries traffic to the internet.

**Example with a VPN (output from a Mac with a VPN on; shortened, VPN server address replaced):**
```
Destination        Gateway            Flags               Netif
default            link#32            UGdScg              utun4
default            192.168.0.1        UGdScIg               en0
10.64.0.1          link#32            UGHdS               utun4
198.51.100.7/32    192.168.0.1        UGdSc                 en0
192.168.0          link#14            UCS                   en0
```

How to read it:
- There are two default routes. The route **without** the `I` flag (interface-scoped) is the primary route. Here it goes through `utun4`: the VPN carries all internet traffic.
- The route with the `I` flag goes through `en0`. Only programs that bind to `en0` use it.
- `198.51.100.7/32 via 192.168.0.1` is the route to the VPN server. The encrypted tunnel packets go through the real router.
- `192.168.0` on `en0` is the local subnet. Local traffic does not go through the VPN.

**Pitfall — local subnet conflicts:** If your home LAN and a remote network (VPN, office, a friend's network) use the same subnet, for example `192.168.1.0/24`, the Mac cannot send traffic to both. §6.3 shows how to prevent this.

**Service order.** If Wi-Fi and Ethernet are both connected, macOS uses the service that is first in the list. Change the order in **System Settings → Network → ⋯ (Action menu) → Set Service Order**, or:

```bash
# [read-only]
networksetup -listnetworkserviceorder
# [changes settings] — put Ethernet first. Use your exact service names, and list all of them.
sudo networksetup -ordernetworkservices "Ethernet" "Wi-Fi" "Thunderbolt Bridge"
```

### 2.3 What DHCP gave you

```bash
# [read-only]
ipconfig getpacket en0     # the full DHCP reply that the Mac accepted
ipconfig getsummary en0    # the configuration state of the interface
ipconfig getoption en0 router
ipconfig getoption en0 domain_name_server   # first DNS server only
```

Example `ipconfig getpacket en0` (shortened):
```
op = BOOTREPLY
ciaddr = 0.0.0.0
yiaddr = 192.168.1.23
siaddr = 0.0.0.0
chaddr = 3c:22:fb:12:34:56
Options count is 7
dhcp_message_type (uint8): ACK 0x5
server_identifier (ip): 192.168.1.1
lease_time (uint32): 0x15180
subnet_mask (ip): 255.255.255.0
router (ip_mult): {192.168.1.1}
domain_name_server (ip_mult): {192.168.1.1}
domain_name (string): lan
end (none):
```

| Field | Meaning |
|-------|---------|
| `yiaddr` | "Your IP address": the address that the server gave |
| `chaddr` | The MAC address that the Mac used in the request. The router sees this MAC address |
| `server_identifier` | The DHCP server. Usually the router. **If it is not your router, there is a second DHCP server on your LAN** (§6.5) |
| `lease_time` | Lease time in seconds, **in hex**. `0x15180` = 86 400 s = 24 hours |
| `router` | Default gateway |
| `domain_name_server` | DNS servers. Often the router itself, which forwards the queries |
| `domain_name` | The local DNS domain (`lan`, `home`, `fritz.box`, ...) |

To convert hex in the shell: `echo $((0x15180))` → `86400`.

**Renew the lease:**
```bash
# [changes settings] — the Mac restarts DHCP on en0. The connection stops for a few seconds.
sudo ipconfig set en0 DHCP
```
GUI: **System Settings → Network → Wi-Fi → Details → TCP/IP → Renew DHCP Lease**.

**Pitfall:** `sudo ipconfig set en0 ...` makes a **temporary** configuration. It stays until the next network change. For a permanent change, use System Settings or `networksetup` (for example `networksetup -setdhcp Wi-Fi`).

**Result `169.254.x.x`:** The Mac did not get a DHCP reply and gave itself a link-local address. See §8.

### 2.4 Static address or DHCP reservation?

| Option | How | Use it for |
|--------|-----|------------|
| DHCP (default) | Nothing to do | Laptops, phones, most devices |
| **DHCP reservation** (recommended) | In the router: bind a MAC address to an IP address | Printers, NAS, servers, Raspberry Pi, cameras |
| Static on the device | [changes settings] `networksetup -setmanual Wi-Fi 192.168.1.10 255.255.255.0 192.168.1.1`, then `networksetup -setdnsservers Wi-Fi 192.168.1.1` (a manual address also needs manual DNS servers; `Empty` removes them) | Only if the device must work without the DHCP server (for example the DHCP server itself) |

**Why a reservation is better:** all addresses stay in one place (the router). You cannot accidentally give the same address to two devices. DNS server and gateway changes reach all devices automatically.

**Pitfall:** A reservation is bound to a MAC address. If the device uses a random (private) MAC address, the reservation does not match. Set the private address to **Fixed** or **Off** for that network on that device (§3.4).

**Pitfall:** If you set a static address, use an address **outside** the DHCP pool. If not, the router can give the same address to another device.

### 2.5 IPv6 on your Mac

```bash
# [read-only]
ifconfig en0 inet6           # IPv6 addresses on en0
ipconfig getra en0           # the last Router Advertisement (prefix, router, DNS)
ipconfig getv6packet en0     # the last DHCPv6 reply (if the network uses DHCPv6)
netstat -rn -f inet6         # IPv6 routing table
ndp -an                      # IPv6 neighbor cache (like ARP)
```

Example output when your ISP and router give IPv6:
```
inet6 fe80::1063:2a9e:278a:fc29%en0 prefixlen 64 secured scopeid 0xe
inet6 2001:db8:4a2c:1:5a1:1b3e:91d0:7c11 prefixlen 64 autoconf secured
inet6 2001:db8:4a2c:1:d1f3:22a9:8e0c:41b7 prefixlen 64 autoconf temporary
```

| Flag | Meaning |
|------|---------|
| `fe80::...%en0` | Link-local. Always present when IPv6 is on |
| `autoconf secured` | Global address from SLAAC. Stable on this network (RFC 7217). Use it for incoming connections |
| `autoconf temporary` | Global address from SLAAC. It changes regularly. The Mac uses it for outgoing connections (privacy) |
| `deprecated` | An old temporary address. It is kept only for existing connections |

**If you see only `fe80::` addresses:** your network has no IPv6 internet. Possible causes: the ISP does not give IPv6, or IPv6 is off on the router.

**Security:** With IPv6, there is **no NAT**. Each device has a global address. Only the IPv6 firewall on the router protects your devices from inbound connections. Check it (§6.2, §9.4).

---

## 3. Wi-Fi from the Mac

### 3.1 The fastest method: Option-click

Hold **Option** and click the Wi-Fi icon in the menu bar. (If the icon is not in the menu bar, add it in **System Settings → Menu Bar → Wi-Fi → Show in Menu Bar**. On macOS 15 and earlier, the pane is **System Settings → Control Center**.) You see:

| Item | Example | What to look for |
|------|---------|------------------|
| IP Address, Router | `192.168.1.23`, `192.168.1.1` | Same as §2 |
| Security | WPA3 Personal | See §3.3 |
| BSSID | `a4:2b:b0:...` | MAC address of the access point radio. Different BSSIDs = different access points or bands |
| Channel | `36 (5 GHz, 80 MHz)` | Band and channel width |
| RSSI | `-58 dBm` | Signal strength (§3.2) |
| Noise | `-92 dBm` | Background noise |
| Tx Rate | `866 Mbps` | Current link rate. Real throughput is approximately half of this value or less |
| PHY Mode | `802.11ax` | Wi-Fi 6 = ax, Wi-Fi 7 = be, Wi-Fi 5 = ac |

### 3.2 Signal quality

| RSSI | Quality | Result |
|------|---------|--------|
| −30 to −55 dBm | Excellent | Full speed |
| −56 to −67 dBm | Good | Good for video calls. −67 dBm is the usual minimum for voice and video |
| −68 to −75 dBm | Weak | Lower speed, some drops |
| below −75 dBm | Bad | Frequent drops |

**SNR (signal-to-noise ratio) = RSSI − Noise.** Example: −58 − (−92) = 34 dB. More than 25 dB is good. Less than 15 dB is bad.

**Bands:**

| Band | Range | Speed | Notes |
|------|-------|-------|-------|
| 2.4 GHz | Longest, through walls | Lowest | Crowded. Use 20 MHz width and non-overlapping channels: 1, 6, or 11 in most regions (1, 5, 9, 13 is also possible in Europe). Many IoT devices support only 2.4 GHz |
| 5 GHz | Medium | High | Many channels. DFS channels (52–144) can stop for a short time when the access point detects radar |
| 6 GHz | Shortest | Highest | Wi-Fi 6E / 7 only. WPA3 is mandatory. Few neighbors |

### 3.3 Wi-Fi security modes

| Mode | Use it? |
|------|---------|
| WPA3 Personal (SAE) | **Yes.** Best for home |
| WPA2/WPA3 Transitional | Yes, if some old devices do not support WPA3 |
| WPA2 Personal (AES/CCMP) | Acceptable, with a long passphrase |
| WPA2 with TKIP, or WPA (WPA1) | **No.** Old and weak. Turn off TKIP |
| WEP | **No.** Broken; an attacker can get the key in minutes |
| Open (no password) | Only for a guest network, and then with client isolation. "Enhanced Open" (OWE) encrypts open networks if all devices support it |

**Passphrase:** Use 4 or more random words, or 16 or more random characters. An attacker who records one connection can try to guess a WPA2 passphrase offline at high speed. Pure WPA3 (SAE) prevents this offline attack. **WPA2/WPA3 Transitional mode does not:** an attacker can still use the WPA2 side. Thus, use a strong passphrase in all modes.

**Turn off WPS** on the router. The WPS PIN method has a known design weakness that lets an attacker find the PIN.

### 3.4 Private Wi-Fi Address (random MAC)

macOS (15 and later), iOS, Android, and Windows can use a different MAC address for each Wi-Fi network.

**System Settings → Wi-Fi → Details (next to the network) → Private Wi-Fi address:**
- **Off** — the Mac uses the hardware MAC address.
- **Fixed** — a random address that stays the same for this network.
- **Rotating** — a random address that changes over time.

```bash
# [read-only]
ifconfig en0 | grep ether              # MAC address in use now
networksetup -getmacaddress en0        # hardware MAC address
```

**How to recognize a random MAC address:** look at the **second hex digit** of the first byte. If it is **2, 6, A, or E**, the address is "locally administered". On phones and laptops, this almost always means a random (private) address. Examples: `a2:...`, `36:...`, `de:...`, `5e:...`. Manufacturer addresses look like `3c:...`, `a4:...`, `00:...`.

Virtual machines, Docker, bridges (for example `bridge0` in §0.2), and some cheap IoT devices also use locally administered addresses. Thus, the rule tells you "not a manufacturer address", not always "random".

**Effects on your network:**

| Effect | Fix |
|--------|-----|
| The router client list shows unknown devices with random MACs | Normal. Identify them by hostname, by time, or by turning devices off one at a time |
| DHCP reservation does not match | Set the device to Fixed or Off for your home network |
| MAC filter blocks the device | Do not use MAC filtering. It is not security: an attacker can copy a MAC address |
| Parental controls lose track of a device | Set Fixed on that device |

**Recommendation:** on your home network, use **Fixed** (privacy from outside, stable for your router). On public networks, use **Rotating**.

### 3.5 More Wi-Fi tools

```bash
# [read-only]
system_profiler SPAirPortDataType      # current network + list of nearby networks with channels
sudo wdutil info                       # detailed Wi-Fi state: RSSI, noise, channel, Tx rate, security
networksetup -getairportpower en0      # Wi-Fi on or off
networksetup -listpreferredwirelessnetworks en0   # saved (known) networks
```

**Wireless Diagnostics app:** Option-click the Wi-Fi icon → **Open Wireless Diagnostics**. Then use **Window → Scan** to see all nearby networks, their channels, and their signal. Use this to select a less crowded 2.4 GHz channel.

**Pitfall — `airport` command removed:** Old guides use `/System/Library/PrivateFrameworks/Apple80211.framework/.../airport -s`. Apple removed this tool in macOS 14.4. Use `wdutil`, `system_profiler`, or Wireless Diagnostics.

**Pitfall — SSID shows `<redacted>`:** Since macOS 15, command-line tools such as `ipconfig getsummary en0` can hide the network name and BSSID, because they are location information. `wdutil` and `system_profiler` can show `<redacted>` too. Options:
- Use the Option-click menu or System Settings.
- For `ipconfig getsummary`: `sudo ipconfig setverbose 1` shows the SSID. This command turns on verbose logging of the IPConfiguration service, and the setting **persists across restarts**. Set it back with `sudo ipconfig setverbose 0` when you are done.

### 3.6 Known networks — a security check

Your Mac joins known networks automatically. An attacker can make an access point with a common name (for example a hotel or airport network name that you used once). If that network was open, your Mac can join the fake network without a question.

**Do this:** open the list of known networks (**System Settings → Wi-Fi**, Known Networks section or **Advanced…**). Remove old open networks. For networks that you keep, consider turning off **Auto-Join**.

```bash
# [changes settings] — remove one saved network. Use the exact name.
sudo networksetup -removepreferredwirelessnetwork en0 "Airport_Free_WiFi"
```

**Wi-Fi passwords:** the **Passwords** app (macOS 15 and later) has a Wi-Fi section. On older macOS, use Keychain Access.

---

## 4. DNS on the Mac

### 4.1 Which DNS servers does the Mac use?

```bash
# [read-only]
scutil --dns | head -40              # the real resolver configuration
networksetup -getdnsservers Wi-Fi    # DNS servers set manually for the service
```

`networksetup -getdnsservers Wi-Fi` says `There aren't any DNS Servers set on Wi-Fi.` when the DNS servers come from DHCP. This is normal.

Example `scutil --dns` (shortened):
```
DNS configuration

resolver #1
  search domain[0] : lan
  nameserver[0] : 192.168.1.1
  if_index : 14 (en0)
  flags    : Request A records
  reach    : 0x00020002 (Reachable,Directly Reachable Address)

resolver #2
  domain   : local
  options  : mdns
  timeout  : 5
  order    : 300000
...
```

- **Resolver #1** is the default resolver. It answers all names that no other resolver matches.
- Resolvers with a `domain` line answer only names in that domain. `local` goes to mDNS (Bonjour). A VPN can add its own domain (split DNS), for example `corp.example.com`.
- `search domain` is added to short names: `ping nas` tries `nas.lan`.

### 4.2 Pitfall: `dig` and `nslookup` do not use the macOS resolver

`/etc/resolv.conf` on macOS says it itself:
```
# This file is not consulted for DNS hostname resolution, address
# resolution, or the DNS query routing mechanism used by most
# processes on this system.
```

- **Apps** (Safari, `curl`, `ping`, `ssh`) use the system resolver (`mDNSResponder`). It uses `/etc/hosts`, mDNS for `.local`, split DNS from VPNs, encrypted DNS profiles, and the cache.
- **`dig`, `nslookup`, and `host`** send queries directly to the first server in `/etc/resolv.conf`. They ignore `/etc/hosts`, `.local` names, per-domain resolvers, and DNS profiles.

**To test what an app sees, use:**
```bash
# [read-only]
dscacheutil -q host -a name example.com    # system resolver, includes /etc/hosts
dns-sd -G v4v6 example.com                 # system resolver; press Ctrl-C to stop
```

Use `dig` when you want to ask one specific server: `dig @1.1.1.1 example.com`.

### 4.3 Flush the DNS cache

```bash
# [changes settings] — clears cached names. Safe.
sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder
```

Do this after you change `/etc/hosts`, DNS servers, or a DNS record that you control. Browsers have their own cache: restart the browser too.

### 4.4 Which resolver does the internet see?

```bash
# [read-only] — system resolver (what apps see); press Ctrl-C to stop
dns-sd -Q o-o.myaddr.l.google.com TXT IN
```

The answer is the address of the DNS resolver that sent the query to Google's server (not your Mac's address). Some resolvers also add `edns0-client-subnet <your network>`. Examples:
- An address of your ISP → the router forwards queries to the ISP.
- A Cloudflare, Google, Quad9, or NextDNS address → that service resolves your queries.
- With a VPN → usually the VPN provider's resolver. If you see your ISP's resolver while the VPN is on, you have a **DNS leak**.

**Pitfall:** `dig +short TXT o-o.myaddr.l.google.com` gives a similar answer, but only for the server in `/etc/resolv.conf` (§4.2). With a DNS profile, a DNS app, or a VPN with split DNS, `dig` and your apps can use different resolvers. For a leak test, use `dns-sd -Q` or a browser.

Web alternative: `https://1.1.1.1/help` (shows if you use Cloudflare and if DNS is encrypted).

### 4.5 Encrypted DNS and who controls DNS

DNS queries on your network can go to different places. This matters for privacy and for DNS filters (§10.3).

| Method | Scope | Check on the Mac |
|--------|-------|------------------|
| Router DNS (from DHCP) | All devices that use DHCP DNS | `scutil --dns` resolver #1 |
| Manual DNS on the Mac | This Mac only. **Not encrypted** | `networksetup -getdnsservers Wi-Fi` |
| DNS profile (DoH/DoT) | This Mac; encrypted | **System Settings → General → Device Management** (older macOS: **Privacy & Security → Profiles**); `sudo profiles list -all` |
| DNS app (NextDNS, Cloudflare WARP, VPN apps) | This Mac; encrypted | **System Settings → Network → VPN & Filters** (on some versions **VPN & Relays**) |
| iCloud Private Relay | Safari, plus DNS queries of all apps | **System Settings → [your name] → iCloud → Private Relay** |
| Browser DoH (Firefox, Chrome, Edge) | That browser only. **It ignores the system and router DNS** | Browser settings ("Secure DNS" / "DNS over HTTPS") |

**Pitfall:** If you use a DNS filter on the router (Pi-hole, AdGuard Home, NextDNS on the router), browser DoH, Private Relay, and VPNs go around it. This is not a bug. Decide what you want: privacy for the device, or control at the network.

### 4.6 Proxies, profiles, and certificates — an interception check

A system proxy, a PAC file, a configuration profile, or an extra trusted root certificate lets software read or redirect your web traffic. Adware, malware, a leftover company profile, or a debugging tool (Charles, mitmproxy, Proxyman) can install them. A proxy is also a frequent cause of "ping works, but web pages do not load".

```bash
# [read-only]
scutil --proxy                           # the proxy settings that apps use now
networksetup -getwebproxy Wi-Fi          # HTTP proxy
networksetup -getsecurewebproxy Wi-Fi    # HTTPS proxy
networksetup -getautoproxyurl Wi-Fi      # PAC file URL
sudo profiles list -all                  # all configuration profiles (device and users)
grep -v '^#' /etc/hosts                  # host entries; normally only localhost lines
ls /etc/resolver                         # per-domain DNS overrides; normally missing or empty
systemextensionsctl list                 # system extensions, including network and content filters
```

In `systemextensionsctl list`, look for network extensions (VPN, DNS proxy, content filter) that you did not install.

**Normal result at home:** in `scutil --proxy`, all `...Enable` values are `0` and there is no `ProxyAutoConfigURLString`. `profiles` shows no profiles, or only profiles that you know.

**Also check trusted root certificates that someone added:**

```bash
# [read-only]
security dump-trust-settings -d    # added by an administrator (system-wide)
security dump-trust-settings       # added by your user
```

The normal result is `No Trust Settings were found`. If a certificate is listed, look at it in **Keychain Access** (since macOS 15 it is not in Utilities; open it with Spotlight), **System** keychain or **login** keychain **→ Certificates**. A root certificate that you do not recognize (not from Apple, and not installed by you or your employer) can let its owner decrypt your HTTPS traffic. Remove it, and remove the profile or app that installed it.

### 4.7 Local names: `.local`, `.lan`, and `home.arpa`

| Name | Protocol | Example |
|------|----------|---------|
| `name.local` | mDNS (Bonjour). Each device announces its own name. No server | `macbook.local`, `printer.local` |
| `name.lan`, `name.home`, `name.fritz.box` | Unicast DNS on the router. The router registers DHCP hostnames | `nas.lan` |
| `name.home.arpa` | The standard domain for home networks (RFC 8375) | `nas.home.arpa` |

**Pitfall:** Do not use `.local` as the domain on your router's DNS server. macOS sends all `.local` queries to mDNS. Use `home.arpa` or the router default.

**Your Mac's names:**
```bash
# [read-only]
scutil --get ComputerName     # friendly name (AirDrop, Sharing)
scutil --get LocalHostName    # Bonjour name: <LocalHostName>.local
scutil --get HostName         # often "not set". This is normal
```

**Security — your name leaks:** The Mac announces its Bonjour name on each network that it joins. A name such as `Johns-MacBook-Pro` tells everyone on a café network who you are. Use a neutral name: **System Settings → General → Sharing → Local hostname → Edit**, and **System Settings → General → About → Name**.

---

## 5. Discover the Devices on Your Network

Start with passive sources. Go to active scans only if necessary.

### 5.1 Source 1: the router client list (best source)

The router's DHCP client list (names: "Attached Devices", "Client List", "DHCP Leases", "Network Map") shows the IP address, the MAC address, and often the hostname of each device that got an address. Start here.

Limits: it does not show devices with a static address, and it can keep old entries.

### 5.2 Source 2: the ARP and NDP caches

```bash
# [read-only]
arp -an           # IPv4: devices that your Mac communicated with recently
arp -an -i en0    # only on en0
ndp -an           # IPv6 neighbors
```

Example:
```
? (192.168.1.1) at a4:2b:b0:11:22:33 on en0 ifscope [ethernet]
? (192.168.1.40) at de:4f:71:aa:bb:cc on en0 ifscope [ethernet]
? (192.168.1.255) at ff:ff:ff:ff:ff:ff on en0 ifscope [ethernet]
```

The cache shows only devices that your Mac talked to. An empty list does not mean "no devices".

### 5.3 Source 3: active discovery

```bash
# [read-only on your Mac; sends packets to all addresses in the subnet]
sudo nmap -sn 192.168.1.0/24          # ping scan; with sudo on the local subnet it uses ARP
sudo arp-scan -I en0 --localnet       # ARP scan of the subnet of en0
```

Example `sudo nmap -sn` output:
```
Nmap scan report for 192.168.1.40
Host is up (0.0062s latency).
MAC Address: DE:4F:71:AA:BB:CC (Unknown)
Nmap scan report for nas.lan (192.168.1.10)
Host is up (0.0031s latency).
MAC Address: 00:11:32:44:55:66 (Synology Incorporated)
```

**Why `sudo`:** As root, nmap sends ARP requests on the local subnet. Each device must answer ARP, even if its firewall blocks ping. Without root, nmap tries TCP connections to ports 80 and 443 only. Then it misses many devices.

`(Unknown)` together with a second hex digit of 2, 6, A, or E usually means a random MAC address (§3.4). `(Private)` is different: the vendor registered the OUI but hid its name.

### 5.4 Source 4: Bonjour (mDNS) services

Many home devices announce their services. This shows **what** a device is, not only that it exists.

```bash
# [read-only] — press Ctrl-C to stop each command
dns-sd -B _services._dns-sd._udp local.   # list all service types on the network
dns-sd -B _airplay._tcp local.            # Apple TV, AirPlay speakers, Macs
dns-sd -B _ipp._tcp local.                # printers
dns-sd -B _googlecast._tcp local.         # Chromecast, Google/Nest speakers
dns-sd -B _hap._tcp local.                # HomeKit accessories
dns-sd -B _smb._tcp local.                # file servers (NAS, Macs with File Sharing)
dns-sd -B _ssh._tcp local.                # devices with SSH on
```

Find the host and port of one service instance:
```bash
dns-sd -L "Living Room" _airplay._tcp local.
dns-sd -G v4v6 Living-Room.local
```

### 5.5 Identify unknown devices

1. **Vendor:** the first three bytes of a manufacturer MAC address are the OUI (vendor ID). nmap shows the vendor. Online: search "OUI lookup" with the first three bytes.
2. **Random MAC?** If the MAC address is random (§3.4), the vendor lookup does not work. Look at the hostname in the router list, or turn your devices off one at a time.
3. **Services:** use Bonjour (§5.4) or a service scan of one device:
   ```bash
   # [read-only on your Mac; sends probes to one device]
   sudo nmap -sV -O 192.168.1.40    # service versions and OS guess
   ```
4. **Still unknown?** Block it in the router, change the Wi-Fi passphrase, and see which of your devices stops working.

**Caution:** Service and OS scans (`-sV`, `-O`, `-p-`) send many unusual packets. Some cheap IoT devices and old printers stop or restart. Scan one device first, not the whole subnet.

### 5.6 Make an inventory

Keep a table. Update it when you add a device.

| IP | MAC | Random? | Vendor / type | Name | Owner | Network (main/guest/IoT) | Reserved? | Updates? |
|----|-----|---------|---------------|------|-------|--------------------------|-----------|----------|
| 192.168.1.1 | a4:2b:b0:11:22:33 | No | Router | router | — | main | — | Auto |
| 192.168.1.10 | 00:11:32:44:55:66 | No | Synology NAS | nas | Me | main | Yes | Auto |
| 192.168.1.40 | de:4f:71:aa:bb:cc | Yes | iPhone | anna-iphone | Anna | main | No | Auto |

The "Updates?" column is a security column. Devices that get no more firmware updates are the largest risk on most home networks (§10).

---

## 6. Router Administration

### 6.1 Get to the admin page

```bash
# [read-only]
route -n get default | grep gateway
```

Open `http://<gateway>` or `https://<gateway>` in a browser. The label on the router usually shows the default address and password.

**Notes:**
- Many routers use a self-signed HTTPS certificate. The browser shows a warning. For your own router on your LAN, this is expected. Check that the address is your gateway.
- Some mesh systems (eero, Google/Nest Wifi, some Deco models) have no web page. You manage them only with a phone app and a cloud account. Then the security of that cloud account is the security of your router: use a strong password and 2FA.
- ISP routers sometimes hide settings, or the ISP manages them remotely (TR-069). You cannot turn this off on most ISP routers. If you want full control, put the ISP router in bridge mode and use your own router.

### 6.2 Router checklist

Do the items in this sequence. The first items give the most security for the least work.

| # | Item | Why | Notes |
|---|------|-----|-------|
| 1 | Change the admin password | Default passwords are public | Unique, in a password manager |
| 2 | Update the firmware; turn on automatic updates | Router vulnerabilities are attacked automatically on the internet | If the vendor stopped updates (end of life), **replace the router** |
| 3 | Turn off remote administration (from WAN) | The admin page must not be reachable from the internet | Use a VPN (§10.4) for remote access |
| 4 | Wi-Fi: WPA3 or WPA2/WPA3; strong passphrase; WPS off | §3.3 | Turn off TKIP and WEP |
| 5 | Check port forwards; remove unused ones | Each forward exposes a device to the internet | §9 |
| 6 | Decide about UPnP and NAT-PMP/PCP | Any device (or malware) on the LAN can open ports without asking you | §6.6 |
| 7 | IPv6 firewall: inbound blocked by default | No NAT in IPv6 (§2.5) | Look for "IPv6 firewall", "Inbound filtering" |
| 8 | Guest network for visitors and IoT devices, with client isolation | Separates devices that you do not trust | §10.2. Check that guests cannot open the router admin page (some routers have an "allow guests to access the local network" setting) |
| 9 | DHCP reservations for servers and printers | Stable addresses | §2.4 |
| 10 | Turn off services that you do not use | Smaller attack surface | Telnet, SSH/web admin on WAN, SMB/USB sharing, DLNA |
| 11 | Logs and notifications | See new devices and attacks | Some routers can send an alert for each new device |
| 12 | Back up the configuration | Fast restore after a reset | Store the file safely; it can contain passwords |

### 6.3 Choose your LAN subnet

Most routers use `192.168.0.0/24` or `192.168.1.0/24`. Many other networks use the same subnets. If you connect from your LAN to a VPN or a remote network with the same subnet, the routing breaks (§2.2).

**Better:** select a less common subnet from the private ranges, for example `10.27.14.0/24` or `192.168.77.0/24`.

**Do not use** these ranges for your LAN:

| Range | Used by |
|-------|---------|
| `172.17.0.0/16` | Docker default bridge network |
| `100.64.0.0/10` | Carrier-grade NAT; Tailscale |
| `192.168.64.0/24` and nearby | macOS virtualization NAT (UTM, Virtualization framework, `container`) |
| `192.168.2.0/24` | macOS Internet Sharing |
| Ranges of your company VPN | Ask your IT department |

**Caution:** If you change the LAN subnet, all reservations, static addresses, and port forwards change. Do it one time, early, and from a wired connection.

### 6.4 Detect double NAT and CGNAT

Turn off any VPN first (a VPN changes your public address). Then compare three addresses:
1. Your Mac's LAN address (§2.1).
2. The **WAN address** of your router (router status page).
3. Your **public address** (§9.1).

| Router WAN address | Result |
|--------------------|--------|
| Same as the public address | Normal. Your router has the public address |
| `100.64.0.0`–`100.127.255.255` | **CGNAT.** Your ISP shares one public address with many customers |
| Private (`10.x`, `172.16–31.x`, `192.168.x`) | **Double NAT.** There is another router in front of your router |
| Public, but different from the public address | CGNAT with public addresses, or the ISP does other NAT |

Fast check from the Mac:
```bash
# [read-only]
traceroute -n -m 4 1.1.1.1
```

```
 1  192.168.1.1     2.1 ms   1.8 ms   1.9 ms     ← your router
 2  192.168.0.1     3.0 ms   2.7 ms   2.8 ms     ← private again: double NAT
 3  100.72.0.1      9.8 ms   9.5 ms   9.9 ms     ← 100.64/10: CGNAT at the ISP
 4  203.0.113.9    10.4 ms  10.2 ms  10.7 ms
```

**Traceroute only suggests the result.** Some ISPs use private or `100.64.0.0/10` addresses on their internal routers, without NAT on your line. Always confirm with the router WAN address.

**Effects:** You cannot use port forwarding to reach your network over IPv4 (CGNAT), or you must configure forwards on both routers (double NAT). Some games and VoIP apps show "strict NAT".

**Fix double NAT:** set the ISP router to bridge mode, **or** set your own router to access point mode (then the ISP router does routing, DHCP, and NAT). Do not run two routers in router mode without a reason.

**Fix CGNAT:** use IPv6, use a VPN or tunnel that does not need inbound ports (Tailscale, WireGuard to a server, Cloudflare Tunnel), or ask the ISP for a public IPv4 address (sometimes at a cost).

### 6.5 Find a rogue DHCP server

A second DHCP server (a second router in router mode, a misconfigured device, or an attacker) gives wrong addresses and gateways to some devices.

```bash
# [read-only]
ipconfig getoption en0 server_identifier
```

If this is not your router's address, find the device with that address.

**Pitfall:** this command shows only the server that your Mac accepted. A rogue server can exist and still not be visible to your Mac. To find **all** DHCP servers, send a DHCP DISCOVER and list each server that answers:

```bash
# [read-only on your Mac; broadcasts one DHCP DISCOVER; gets no lease] — needs nmap
sudo nmap --script broadcast-dhcp-discover -e en0
```

The script waits approximately 10 seconds. It uses a fake MAC address, so your Mac's lease does not change. Each answer shows a `Server Identifier`. More than one server address = a second DHCP server on the LAN. The line `WARNING: No targets were specified, so 0 hosts scanned.` is normal: the script output is above it.

To watch DHCP traffic over a longer time:
```bash
# [read-only] — in Terminal window 1
sudo tcpdump -i en0 -n -v 'udp port 67 or udp port 68'
# [changes settings] — in Terminal window 2
sudo ipconfig set en0 DHCP
```

Look for OFFER or ACK packets from more than one server address. If the Mac has a valid lease, it often sends only a REQUEST (no DISCOVER), and only the known server answers. Thus, leave tcpdump on for some time: other devices that join the network send DISCOVERs too.

### 6.6 UPnP and NAT-PMP/PCP

These protocols let a device on the LAN ask the router to open a port to the internet. Game consoles, some VoIP apps, and some NAS apps use them.

**Risk:** the router does not ask you. Malware on any device, or a vulnerable IoT device, can expose itself or other devices to the internet.

**See what is open now:**
```bash
# [read-only]
upnpc -l          # needs miniupnpc. Lists the router (IGD) and the current UPnP port mappings
dns-sd -X         # asks the router for its external address; press Ctrl-C to stop
```

- If `upnpc -l` lists mappings, you see which internal device opened which external port. If it finds no IGD, UPnP is off (or blocked).
- `dns-sd -X` without arguments asks only for the external address; it opens no port. (This form is not in `dns-sd -H`; it comes from the mDNSResponder source.) If it shows an external address, the router answered a port-mapping protocol (NAT-PMP/PCP, or UPnP as a fallback). Use the router admin page to see which protocol is on.

**Recommendation:**
- Turn UPnP and NAT-PMP/PCP off.
- If a game console needs them: keep them on, but check the mapping list from time to time, and keep all devices updated.
- Do not turn on "DMZ host". It forwards **all** inbound ports to one device.

---

## 7. What Your Mac Exposes

### 7.1 Listening ports

A listening port is a service that waits for connections.

```bash
# [read-only]
sudo lsof -nP -iTCP -sTCP:LISTEN      # TCP services (all users)
sudo lsof -nP -iUDP                   # UDP sockets
sudo lsof -nP +c 0 -iTCP -sTCP:LISTEN # same, with full process names
```

Without `sudo`, `lsof` shows only your own processes and prints no error about the others.

Example output (shortened):
```
COMMAND     PID USER   FD   TYPE DEVICE SIZE/OFF NODE NAME
launchd       1 root   12u  IPv6 0x...       0t0  TCP *:22 (LISTEN)
rapportd    612 anna    9u  IPv4 0x...       0t0  TCP *:49152 (LISTEN)
ControlCe   701 anna   10u  IPv4 0x...       0t0  TCP *:7000 (LISTEN)
ControlCe   701 anna   11u  IPv4 0x...       0t0  TCP *:5000 (LISTEN)
postgres   1290 anna    7u  IPv4 0x...       0t0  TCP 127.0.0.1:5432 (LISTEN)
node       2311 anna   23u  IPv6 0x...       0t0  TCP *:3000 (LISTEN)
```

**Read the `NAME` column:**

| Address | Who can connect |
|---------|-----------------|
| `127.0.0.1:port`, `[::1]:port` | Only programs on this Mac. Safe |
| `*:port` | **All interfaces**: every device on the network that you are connected to (home, café, hotel) |
| `192.168.1.23:port` | Devices that can reach that address |

**Common macOS listeners:**

| Process | Port | Reason | How to turn off |
|---------|------|--------|-----------------|
| `launchd` | 22 | Remote Login (SSH) | **General → Sharing → Remote Login** (macOS 14+: in the **Advanced** section) |
| `launchd` / `screensharingd` | 5900 | Screen Sharing / Remote Management | **General → Sharing** |
| `launchd` / `smbd` | 445 | File Sharing | **General → Sharing** |
| `ControlCenter` | 5000, 7000 | **AirPlay Receiver** | **General → AirDrop & Handoff → AirPlay Receiver** |
| `rapportd` | random high port | Continuity (Handoff, Universal Clipboard) | Turning it off also turns off Continuity features. Usually leave it on |
| `mDNSResponder` | UDP 5353 | Bonjour | Do not turn off. Many functions need it |
| `node`, `python`, `java`, `ruby` | 3000, 5173, 8000, 8080, ... | Development servers | Bind them to `127.0.0.1` (§7.3) |

**Pitfall — port 5000:** Since macOS 12, AirPlay Receiver uses ports 5000 and 7000. Development tools that use port 5000 (for example Flask) can fail with "address already in use". Change the port of your tool, or turn off AirPlay Receiver.

### 7.2 Sharing services: check all of them

**System Settings → General → Sharing.** Turn off each service that you do not use:
- File Sharing, Media Sharing, Screen Sharing, Printer Sharing, Internet Sharing, Bluetooth Sharing, Content Caching
- **Advanced:** Remote Management, Remote Login, Remote Application Scripting

```bash
# [read-only]
sudo systemsetup -getremotelogin      # needs Full Disk Access for Terminal on new macOS
```

If `systemsetup` says that it needs Full Disk Access, use the `lsof` check for port 22 (§7.1) or the Sharing pane.

**If you need Remote Login (SSH):** use key authentication only, and limit access to some users in the Sharing pane ("Allow access for: Only these users").

### 7.3 Development servers: bind to localhost

Many development servers listen on `*` (all interfaces). Then a device in the same café can open your app.

| Tool | Local only |
|------|------------|
| Python | `python3 -m http.server 8000 --bind 127.0.0.1` |
| Vite | Default is local. `--host` exposes it to the LAN |
| Node/Express | `app.listen(3000, '127.0.0.1')` |
| Docker | `docker run -p 127.0.0.1:8080:80 ...` (`-p 8080:80` listens on all interfaces, and the signed Docker process can be auto-allowed by the macOS firewall) |

### 7.4 Active connections

```bash
# [read-only]
lsof -nP -i | grep ESTABLISHED                 # your processes, current connections
sudo lsof -nP -iTCP -sTCP:ESTABLISHED          # all processes, TCP
nettop -m tcp                                  # live view per process; press q to stop
nettop -P -L 1                                 # one sample, per process, in CSV format
netstat -an -p tcp | grep LISTEN               # listening TCP ports (no process names)
```

**Question to ask for each unknown connection:** Which process? (`COMMAND` and `PID`) Which destination? Is the process signed and expected?
```bash
ps -p 2311 -o pid,user,command      # full command line of PID 2311
codesign -dv --verbose=2 /path/to/App.app 2>&1 | grep -E 'Authority|Identifier'
```

### 7.5 The macOS application firewall

The macOS firewall controls **incoming** connections, **per app**. It does not control outgoing connections.

The firewall is **off by default**.

```bash
# [read-only]
/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate
/usr/libexec/ApplicationFirewall/socketfilterfw --getstealthmode
/usr/libexec/ApplicationFirewall/socketfilterfw --getblockall
/usr/libexec/ApplicationFirewall/socketfilterfw --getallowsigned   # shows built-in and downloaded settings
/usr/libexec/ApplicationFirewall/socketfilterfw --listapps
```

```bash
# [changes settings]
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --setstealthmode on
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --setallowsignedapp off   # do not auto-allow downloaded signed apps
```

GUI: **System Settings → Network → Firewall → Options**.

| Option | Effect | Recommendation |
|--------|--------|----------------|
| Firewall on | macOS asks you when an app wants to accept incoming connections | **On**, especially on laptops |
| Block all incoming connections | Blocks all incoming connections except basic services (DHCP, Bonjour, IPsec). Sharing services stop | On for public networks if you need nothing incoming |
| Automatically allow built-in software | Apple services can accept connections | Leave on, or AirPlay/Continuity can break |
| Automatically allow downloaded signed software | All signed apps can accept connections without a question | **Turn off** for more control |
| Stealth mode | The Mac does not answer ping or probes to closed ports | On for laptops |

**Pitfall:** The firewall works per app, not per port. A port in the `lsof` list can still be blocked by the firewall, and an allowed app can be reachable on all its ports. Test from a second device (§7.6) to know for certain.

**Outgoing control:** Use LuLu (free, open source, from Objective-See) or Little Snitch (paid). They show which app connects to which server and let you block it.

**pf (packet filter):** macOS also includes `pf`, a firewall that works per port and address (`sudo pfctl -s info`). It is for advanced users. macOS updates can replace `/etc/pf.conf`. Some apps (Internet Sharing, VPNs) use `pf`. Use the application firewall unless you have a specific need.

### 7.6 Test your Mac from another device

The only way to know what the network sees is to test from the network. On a second computer on the same LAN:

```bash
# [read-only on the second computer; sends probes to the Mac]
nmap -Pn 192.168.1.23                  # 1000 most common TCP ports
nmap -Pn -p 22,445,3000,5000,5900,7000 192.168.1.23
nc -vz -G 3 192.168.1.23 22            # one port (macOS nc; on Linux use -w 3)
```

Do this two times: with the firewall off and with the firewall on. Compare. **Turn the firewall on again after the test.**

---

## 8. Troubleshooting, Layer by Layer

### 8.1 The method

Start at the bottom. Go up only when the layer works.

| # | Layer | Test | Good result | If it fails |
|---|-------|------|-------------|-------------|
| 1 | Link | `ifconfig en0 \| grep status`; Option-click Wi-Fi | `status: active`; RSSI better than −70 dBm | Wi-Fi off, wrong network, weak signal, cable |
| 2 | Address | `ipconfig getifaddr en0` | An address in your LAN subnet | Empty or `169.254.x.x`: no DHCP reply (§8.2) |
| 3 | Gateway | `ping -c 5 192.168.1.1` | Replies, < 5 ms on Ethernet, < 20 ms on Wi-Fi | Wi-Fi problem, wrong gateway, router problem |
| 4 | Internet (IP) | `ping -c 5 1.1.1.1` | Replies | Router WAN problem, ISP problem |
| 5 | DNS | `dscacheutil -q host -a name example.com` | An address | DNS server problem (§4) — try `dig @1.1.1.1 example.com` |
| 6 | Application | `curl -sSI https://example.com` | `HTTP/2 200` or a redirect | Proxy (§4.6), TLS, firewall, the server itself |

**Result:** "ping 1.1.1.1 works but names do not resolve" = DNS problem. "ping to the gateway fails" = the problem is in your home, not at the ISP.

**Pitfall:** Some devices and servers do not answer ping. No reply is not always a failure. Test with a TCP connection: `nc -vz -G 3 192.168.1.1 443`.

### 8.2 Address `169.254.x.x` (no DHCP)

1. Look at the router: Is it on? Is the DHCP server on? Is the DHCP pool full (too many devices)?
2. Renew: `sudo ipconfig set en0 DHCP`.
3. Watch the DHCP traffic (§6.5). Do you see DISCOVER and no OFFER? Then the server does not answer.
4. MAC filter or "block new devices" on the router? With a random MAC (§3.4), the router sees a new device.
5. On a guest network or a mesh node: restart the node.

### 8.3 Ping, traceroute, and mtr

```bash
# [read-only]
ping -c 20 192.168.1.1                 # Wi-Fi quality to the router: look at loss and max time
ping -c 20 1.1.1.1                     # internet path
traceroute -n 1.1.1.1                  # UDP probes (default)
traceroute -n -I 1.1.1.1               # ICMP probes, if UDP probes show only * * *
sudo mtr -n -r -c 50 1.1.1.1           # 50 probes to each hop, then a report
```

**How to read loss in traceroute and mtr:**
- Loss at **one middle hop only**, and no loss at the last hop: normal. Routers give low priority to replies to probes. **This is not a problem.**
- Loss that starts at one hop and **continues to the last hop**: a real problem at or after that hop.
- Loss already at **hop 1** (your router): Wi-Fi or LAN problem.

### 8.4 Speed and responsiveness

```bash
# [read-only]
networkQuality             # download, upload, and responsiveness
networkQuality -v          # more details
networkQuality -s          # download and upload tests one after the other
networkQuality -I en0      # test through one interface
```

Example (shortened):
```
Uplink capacity: 38.412 Mbps
Downlink capacity: 312.775 Mbps
Responsiveness: Medium (643 RPM)
Idle Latency: 14.250 milliseconds
```

- **Capacity** = throughput.
- **Responsiveness (RPM, round trips per minute)** = how fast the connection stays when it is loaded. Higher is better. Some macOS versions show the value also in milliseconds. Low responsiveness (for example < 300 RPM) together with a low idle latency means **bufferbloat**: video calls stutter when someone downloads.

**Fix bufferbloat:** turn on SQM (Smart Queue Management, fq_codel or CAKE) on the router, if it supports it. Set the limit to approximately 90% of your real speed.

**Separate Wi-Fi problems from ISP problems:** Run the test from a computer on Ethernet. If Ethernet is fast and Wi-Fi is slow, the problem is Wi-Fi.

**Test the LAN without the internet (iperf3):**
```bash
# On a wired computer (the server):
iperf3 -s
# On the Mac (the client):
iperf3 -c 192.168.1.10           # upload from the Mac
iperf3 -c 192.168.1.10 -R        # download to the Mac
```

### 8.5 Application-level tests

```bash
# [read-only]
curl -sS -o /dev/null -w 'dns:%{time_namelookup}s connect:%{time_connect}s tls:%{time_appconnect}s total:%{time_total}s\n' https://example.com
nc -vz -G 3 192.168.1.10 445     # is TCP port 445 open on the NAS?
nc -vzu 192.168.1.1 53           # UDP test; results are not reliable (UDP has no handshake)
```

If `dns` time is high (> 0.2 s), DNS is slow. If `connect` is high, the network path is slow.

### 8.6 Packet capture

```bash
# [read-only] — press Ctrl-C to stop
sudo tcpdump -i en0 -n 'arp or udp port 67 or udp port 68'   # ARP and DHCP
sudo tcpdump -i en0 -n 'udp port 53'                          # unencrypted DNS
sudo tcpdump -i en0 -n host 192.168.1.40                     # all traffic to/from one device
sudo tcpdump -i en0 -n -w capture.pcap                       # save to a file for Wireshark
```

**macOS extra — see the process for each packet:**
```bash
# [read-only]
sudo tcpdump -k -n -i pktap,en0 'src host 192.168.1.23 and tcp[tcpflags] & tcp-syn != 0 and tcp[tcpflags] & tcp-ack == 0'
```
Replace `192.168.1.23` with your Mac's address. This shows each new outgoing TCP connection with the process name and PID. `pktap` and `-k` are Apple extensions.

**What you can see:**
- On Wi-Fi and on switched Ethernet, you see your own traffic plus broadcast and multicast traffic (ARP, DHCP, mDNS, SSDP). You do **not** see the unicast traffic of other devices.
- Most traffic is encrypted (HTTPS, DoH). You see addresses, ports, and sizes, not content.
- DNS queries from apps go through `mDNSResponder`. In a pktap capture, the process for DNS packets is `mDNSResponder`, not the app.

**Caution:** Capture files contain private data (names, addresses, sometimes passwords of old protocols). Delete them when you are done.

---

## 9. Your Network from the Outside

### 9.1 Your public addresses

```bash
# [read-only] — sends one request to an external service (icanhazip.com)
curl -4 -s https://icanhazip.com     # public IPv4 address
curl -6 -s https://icanhazip.com     # public IPv6 address (fails if you have no IPv6)
```

- With a full-tunnel VPN on, you see the address of the VPN server, not your own.
- iCloud Private Relay does not change this result: it carries Safari traffic, DNS, and unencrypted HTTP, not HTTPS requests from `curl`. Safari with Private Relay shows a relay address.
- Compare the IPv4 address with the router WAN address (§6.4).

### 9.2 Port forwards and exposed services

List all ways that the internet can reach a device in your home:

| Source | Where to check |
|--------|----------------|
| Port forwards (virtual servers) | Router admin page |
| UPnP / NAT-PMP mappings | `upnpc -l` (§6.6), router page |
| DMZ host | Router admin page — should be off |
| IPv6 inbound rules / "pinholes" | Router IPv6 firewall page |
| Cloud relays (camera apps, NAS cloud access, remote desktop apps) | The settings of each device or app. No port is open, but the vendor's cloud can reach the device |

**Rule:** forward a port only to a service that is updated, uses strong authentication, and must be public. For your own access from outside, use a VPN (§10.4) instead.

### 9.3 Test from outside

Testing from your own LAN does not show what the internet sees. Many routers do not support connections from the LAN to their own public address ("hairpin NAT"). Routers that support it use different rules for these connections.

Options:
1. **Phone hotspot:** turn off Wi-Fi on a second computer, connect it to your phone's mobile hotspot, then:
   ```bash
   # [read-only on that computer; sends probes to your public address]
   nmap -Pn -p 21,22,23,80,443,445,3389,5900,8080,8443 <your-public-IPv4>
   ```
2. **Online port scanner:** for example GRC ShieldsUP!, or the port check of your router vendor.
3. **Passive check:** search your public address on `shodan.io` or Censys (`censys.com`). These services scan the internet continuously and show what they found.

**Expected result for a normal home network:** all ports "filtered" or "closed", except ports that you forward on purpose.

**With CGNAT:** inbound IPv4 connections do not reach your router. The test shows the ISP's address. IPv6 can still be reachable (§9.4).

### 9.4 IPv6 exposure

With IPv6, each device has a global address. The router firewall must block unrequested inbound IPv6 traffic.

Test (from outside, on a network with IPv6, for example mobile data):
```bash
# [read-only] — use the "secured" (stable) address of the Mac from §2.5
nmap -6 -Pn -p 22,445,5900 2001:db8:4a2c:1:5a1:1b3e:91d0:7c11
```

If the ports are "open" from outside, the IPv6 firewall on the router is off or permits inbound traffic. Fix the router. Do not turn off IPv6 on the Mac as the only fix: other devices are exposed in the same way.

---

## 10. Security Hardening Plan

### 10.1 Threats on a home network (most likely first)

1. **Outdated router or IoT device** with a known vulnerability, attacked automatically from the internet or from inside.
2. **Exposed services:** port forwards, UPnP mappings, an open IPv6 firewall, remote admin.
3. **Weak Wi-Fi security:** WEP/WPA/TKIP, short passphrase, WPS.
4. **A compromised device on the LAN** (malware on a PC, a cheap camera) that attacks other devices on the same LAN.
5. **Public networks:** fake access points, other users on the same café network.
6. **Account takeover** of the router or mesh cloud account.

### 10.2 Segmentation: keep untrusted devices separate

| Level | How | Effort | Limits |
|-------|-----|--------|--------|
| **Simple (start here)** | Put IoT devices and visitors on the **guest network** with client isolation | Low | Casting (AirPlay, Chromecast) and smart home control from your phone often stop working, because mDNS does not cross networks |
| Middle | Separate IoT Wi-Fi network (some routers support 3 networks) | Medium | Same limits as above |
| Advanced | VLANs with firewall rules between them (UniFi, OPNsense, OpenWrt, MikroTik). Permit main → IoT, block IoT → main. Use an mDNS reflector for casting | High | Needs prosumer hardware and time |

**Simplification:** If your devices must talk to each other (smart speakers, TV, phone), segmentation can cost more than it gives. Then spend the effort on updates and on removing devices that get no more updates.

### 10.3 DNS filtering for the whole network

A DNS filter blocks known malware, tracking, and ad domains for all devices.

| Option | Where it runs | Notes |
|--------|---------------|-------|
| Filtering DNS service (Quad9 `9.9.9.9`, Cloudflare `1.1.1.2`, NextDNS, AdGuard DNS) | Set it as the DNS server on the router | Simplest. No hardware |
| Pi-hole or AdGuard Home | Raspberry Pi, NAS, Docker | Local statistics and control. One more device to maintain. **If it stops, DNS stops.** Run a second instance, or monitor it. Do not give clients an unfiltered second resolver: clients use both, and the filter then fails part of the time |
| Router feature | Some routers include it | Check that it is updated |

**Bypass:** devices with hardcoded DNS (some streaming devices), browser DoH, VPNs, and Private Relay go around it (§4.5). On an advanced router, you can redirect all outbound port 53 traffic to your resolver. You cannot redirect DoH this way.

### 10.4 Remote access to your home

| Option | Open ports? | Recommendation |
|--------|-------------|----------------|
| Port forward to the service (NAS web page, camera, SSH) | Yes | **Avoid.** The service is exposed to the whole internet |
| WireGuard VPN on the router | One UDP port | Good. Fast. Needs a public IPv4 address or IPv6 (no CGNAT) |
| Tailscale / ZeroTier (mesh VPN) | No | **Simplest.** Works with CGNAT and double NAT. Depends on a third-party coordination service |
| Cloudflare Tunnel | No | For web services. Traffic goes through Cloudflare |
| Vendor cloud access (NAS, camera apps) | No | Easy, but you trust the vendor's cloud security |

### 10.5 Your Mac on other networks

- Firewall **on**, stealth mode **on** (§7.5).
- Sharing services **off** (§7.2). Development servers on `127.0.0.1` (§7.3).
- Private Wi-Fi address **Rotating** on public networks (§3.4).
- **Limit IP address tracking** stays on (Wi-Fi Details).
- AirDrop set to **Contacts Only** or **No One** (**General → AirDrop & Handoff**), and AirPlay Receiver off.
- Use a VPN or iCloud Private Relay on untrusted networks.
- Keep macOS updated: **System Settings → General → Software Update → Automatic Updates**: turn on all options, including **Install system data files and security updates**. Keep **Background Security Improvements** on (macOS 26 and later; older macOS: **Security Responses and system files**).
- Remove old open networks from known networks (§3.6).
- A neutral computer name (§4.7).

### 10.6 Checklists

**Day 1 (one hour):**
- [ ] Router admin password changed; firmware updated; auto-update on
- [ ] Default passwords changed on NAS, cameras, printers, and other devices; unused cloud/remote features off
- [ ] Remote administration off; WPS off; UPnP decided (§6.6)
- [ ] Wi-Fi WPA3 or WPA2/WPA3 with a strong passphrase
- [ ] Mac firewall on; unused sharing services off
- [ ] No unknown port forwards; no DMZ host

**Month 1:**
- [ ] Device inventory (§5.6), with the update status of each device
- [ ] Guest network for visitors and IoT devices
- [ ] External port test over IPv4 and IPv6 (§9.3, §9.4)
- [ ] Router configuration backup

**Every 3 months:**
- [ ] Router firmware version; vendor support status
- [ ] `upnpc -l`, port forwards, and the router client list: anything new?
- [ ] `sudo lsof -nP -iTCP -sTCP:LISTEN` on each Mac: anything new?
- [ ] Remove devices that you do not use

---

## 11. Exercises

### 11.1 Labs on your own network

Do these labs on your own network. Write the results in your notebook. The Answer Key shows what to look for.

1. **Lease time.** Run `ipconfig getpacket en0`. Find the DHCP server, the gateway, the DNS server, and the lease time in hours.
2. **Primary route.** Run `netstat -rn -f inet | grep default` with your VPN off, then with your VPN on (if you have one). Which line is the primary route each time?
3. **`dig` versus the system resolver.** Add the line `127.0.0.1 lab-test.home.arpa` to `/etc/hosts` ([changes settings]: `sudo nano /etc/hosts`). Then run `dscacheutil -q host -a name lab-test.home.arpa` and `dig +short lab-test.home.arpa`. Compare. Remove the line when you are done.
4. **DHCP in packets.** Run the two commands of §6.5. How many DHCP messages do you see? Which types?
5. **Inventory.** Run `sudo nmap -sn <your subnet>`. Compare with the router client list. How many devices use a random MAC address?
6. **Exposure.** Run `sudo lsof -nP -iTCP -sTCP:LISTEN`. For each line, write: process, port, local only or all interfaces, needed or not.
7. **NAT type.** Find your router WAN address and your public IPv4 address. Do you have CGNAT, double NAT, or neither?

### 11.2 Interpretation problems

8. A device has the MAC address `7a:31:c9:05:e2:10`. Another device has `f4:5c:89:0a:11:22`. Which one uses a random MAC address? Why?

9. `ipconfig getpacket en0` shows `lease_time (uint32): 0x1c20`. What is the lease time?

10. A Mac shows this output. Which services can a device on the same café Wi-Fi reach?
    ```
    COMMAND     PID USER   FD   TYPE  NODE NAME
    ControlCe   701 anna   11u  IPv4  TCP *:5000 (LISTEN)
    postgres   1290 anna    7u  IPv4  TCP 127.0.0.1:5432 (LISTEN)
    python3    3001 anna    4u  IPv4  TCP *:8000 (LISTEN)
    redis-ser  3120 anna    6u  IPv6  TCP [::1]:6379 (LISTEN)
    ```

11. A user says: "`ping 1.1.1.1` works, but Safari shows 'cannot find server'. `dig example.com` works too." What is the probable problem? Which command do you use to confirm it?

12. A Mac shows:
    ```
    $ ipconfig getoption en0 server_identifier
    192.168.1.50
    $ ipconfig getoption en0 router
    192.168.1.50
    ```
    The router is `192.168.1.1`. Other devices work normally. What is the problem?

13. `traceroute -n -m 3 1.1.1.1` shows hop 1 `192.168.1.1`, hop 2 `100.80.0.1`. What does hop 2 tell you? Can you use port forwarding for a game server over IPv4?

14. mtr shows 40% loss at hop 5 and 0% loss at hops 6 to 10 (the last hop). Is there a problem at hop 5?

15. `networkQuality` shows "Downlink capacity: 480 Mbps" and "Responsiveness: Low (180 RPM)". Users complain that video calls stutter when someone downloads a large file. What is the cause? What is the fix?

16. Your home LAN uses `192.168.1.0/24`. When you connect to the office VPN, you cannot reach your home printer `192.168.1.30`, and you also cannot reach the office server `192.168.1.30`. Explain. What is the permanent fix?

17. You run `ifconfig en0 inet6` and see only one address: `fe80::...%en0 prefixlen 64 secured`. What does this mean?

18. A router WAN page shows `100.70.12.5`. `curl -4 https://icanhazip.com` shows `198.51.100.23`. What does this mean for remote access to a camera in your home?

---

## 12. Quick-Reference Cheat Sheet

**Identity and routing**
```bash
networksetup -listallhardwareports    # interface names
ifconfig en0                          # addresses, MAC, status
ipconfig getifaddr en0                # IPv4 address
route -n get default                  # gateway and interface
netstat -rn -f inet                   # routing table (I flag = scoped route)
scutil --nwi                          # active interfaces
ipconfig getpacket en0                # DHCP details (lease_time is hex)
sudo ipconfig set en0 DHCP            # renew DHCP
ifconfig en0 inet6; ipconfig getra en0  # IPv6
```

**Wi-Fi**
```bash
# Option-click the Wi-Fi icon
system_profiler SPAirPortDataType
sudo wdutil info
networksetup -listpreferredwirelessnetworks en0
```

**DNS**
```bash
scutil --dns                                    # real resolver configuration
dscacheutil -q host -a name example.com         # system resolver (what apps see)
dig @1.1.1.1 example.com                        # one specific server (ignores /etc/hosts)
sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder
dns-sd -Q o-o.myaddr.l.google.com TXT IN       # which resolver Google sees (Ctrl-C)
scutil --proxy                                  # proxy settings
```

**Devices**
```bash
arp -an; ndp -an
sudo nmap -sn 192.168.1.0/24
sudo arp-scan -I en0 --localnet
dns-sd -B _services._dns-sd._udp local.
```

**Exposure**
```bash
sudo lsof -nP -iTCP -sTCP:LISTEN
/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate
upnpc -l
curl -4 -s https://icanhazip.com; curl -6 -s https://icanhazip.com
```

**Troubleshooting**
```bash
ping -c 5 <gateway>; ping -c 5 1.1.1.1
traceroute -n 1.1.1.1
sudo mtr -n -r -c 50 1.1.1.1
networkQuality -v
nc -vz -G 3 <host> <port>
sudo tcpdump -i en0 -n 'udp port 67 or udp port 68'
```

**Random MAC:** second hex digit 2, 6, A, or E (locally administered: usually random; VMs and bridges also use it).

**Address meanings:** `169.254.x.x` = no DHCP reply · `100.64–127.x.x` on WAN = CGNAT · private on WAN = double NAT · `*:port` in lsof = reachable from the network.

**Common home ports:**

| Port | Service |
|------|---------|
| TCP 22 | SSH (Remote Login) |
| UDP 53 / TCP 53 | DNS |
| UDP 67/68 | DHCP |
| TCP 80 / 443 | Web, router admin |
| TCP 445 | SMB file sharing |
| UDP 1900 | SSDP / UPnP discovery |
| TCP 3389 | Windows Remote Desktop |
| TCP 5000, 7000 | AirPlay Receiver (macOS) |
| UDP 5351 | NAT-PMP / PCP |
| UDP 5353 | mDNS / Bonjour |
| TCP 5900 | Screen Sharing / VNC |
| TCP 8008, 8009 | Chromecast |
| UDP 51820 | WireGuard (default) |

---

## Answer Key

**§11.1 Labs**
1. `server_identifier` = DHCP server. `router` = gateway. `domain_name_server` = DNS. Convert `lease_time` with `echo $((0x...))`, then divide by 3600. Typical home values: 12 h, 24 h, or 7 days.
2. Without VPN: one `default` line without the `I` flag, on `en0` (or your Ethernet device). With a full-tunnel VPN: the line without `I` is on a `utun` interface. The `en0` default route stays, with the `I` flag. A split-tunnel VPN does not change the default route; it adds routes for the company networks only.
3. `dscacheutil` returns `127.0.0.1` (the system resolver reads `/etc/hosts`). `dig` returns nothing (it asks the DNS server directly and ignores `/etc/hosts`). This is why you test apps with `dscacheutil` or `dns-sd -G`.
4. 2 or 4 messages. If the Mac has a valid lease for this network, it often asks again for the same address (INIT-REBOOT): you see only REQUEST and ACK. If not, you see all 4 DORA messages (§7.1 of the Networking guide). Both results are normal. More than one OFFER from different servers is not normal (§6.5).
5. nmap and the router list are usually different: the router list can have old entries and misses static devices; nmap misses devices that are asleep. Phones, tablets, and new laptops usually show a random MAC address.
6. Compare with the table in §7.1. All `*:port` lines that you do not need: turn off the service, or bind it to `127.0.0.1`.
7. See the table in §6.4.

**§11.2 Interpretation**

8. `7a:31:c9:05:e2:10` is random. The second hex digit is `a`, one of 2, 6, A, E (the locally administered bit is set). `f4:...` has the second digit `4`: a manufacturer address.

9. `0x1c20` = 1×4096 + 12×256 + 2×16 + 0 = 7200 seconds = **2 hours**. Check: `echo $((0x1c20))`.

10. Ports **5000** (AirPlay Receiver, `ControlCenter`) and **8000** (`python3`) listen on `*`, so devices on the café network can connect to them (if the firewall permits it). PostgreSQL (`127.0.0.1`) and Redis (`[::1]`) are local only. Fix: turn off AirPlay Receiver on public networks; start the Python server with `--bind 127.0.0.1`; turn on the firewall.

11. The IP path works, and the DNS server in `/etc/resolv.conf` answers `dig`. But Safari uses the system resolver. Probable causes: a broken DNS profile or DNS app, a VPN split-DNS configuration, a wrong `/etc/hosts` entry, or a bad cached entry. Confirm with `dscacheutil -q host -a name example.com` and `scutil --dns`. Then flush the cache (§4.3) and check the profiles and VPN & Filters settings (§4.5). If names resolve but pages still do not load, check for a proxy with `scutil --proxy` (§4.6).

12. **A rogue DHCP server** at `192.168.1.50` (for example a second router in router mode, connected with a LAN port). Some devices get their lease from it and use it as the gateway. Find the device with `arp -an | grep 192.168.1.50` (MAC address → vendor), then turn off its DHCP server or set it to access point mode.

13. `100.80.0.1` is in `100.64.0.0/10`: your ISP **probably** uses **CGNAT**. Confirm on the router WAN page: if the WAN address is also in `100.64.0.0/10`, it is CGNAT. (Some ISPs use these addresses on internal routers only.) With CGNAT, you cannot forward ports for inbound IPv4 connections, because your router does not have the public address. Use IPv6, a tunnel or mesh VPN, or ask the ISP for a public IPv4 address.

14. **No.** The loss does not continue to the later hops. The router at hop 5 gives low priority to replies to probes. This is normal.

15. **Bufferbloat.** The capacity is high, but latency increases very much under load (low RPM). Turn on SQM (fq_codel or CAKE) on the router and set it to approximately 90% of the real speeds.

16. Both networks use `192.168.1.0/24`. The Mac has two routes for the same subnet, and it can send packets for `192.168.1.30` to only one of them. Depending on the VPN, one or both connections fail. Permanent fix: change the home LAN to a less common subnet (§6.3), for example `10.27.14.0/24`.

17. IPv6 is on in macOS, but the Mac did not get a global IPv6 address. There is no IPv6 router advertisement on the network: the ISP does not give IPv6, or IPv6 is off on the router. Check with `ipconfig getra en0` (empty output = no router advertisement).

18. The router has a CGNAT address (`100.64.0.0/10`). The public address `198.51.100.23` belongs to the ISP and is shared with other customers. Port forwarding on your router cannot work for IPv4. Use a mesh VPN (Tailscale), a tunnel, the camera vendor's cloud (if you trust it), or IPv6 with a firewall rule for that one device.

---

*Do the labs again after each change to your network. A network that you have measured is a network that you understand.*
