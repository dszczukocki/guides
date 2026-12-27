# Networking

Every backend service depends on the network, and most production incidents involve it. Timeouts, resets, DNS failures and MTU problems look like application bugs until you read the packets. The three projects below teach you to see the network at packet level, to build a core protocol (DNS) yourself, and to run a real VPN. After them you can diagnose network faults with evidence instead of guesses.

Use only your own machines, your own lab and your own VPS. Do not capture traffic on networks that you do not own or administer.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [Packet-level debugging lab](#1-packet-level-debugging-lab) | S | ★☆☆ | tcpdump, Wireshark, scapy, DNS/TCP/TLS 1.3/HTTP traces, `tc netem`, fault diagnosis |
| 2 | [Recursive DNS resolver from scratch](#2-recursive-dns-resolver-from-scratch) | M | ★★☆ | DNS wire format, UDP and TCP sockets, iterative resolution, caching, `dig +trace` |
| 3 | [WireGuard site-to-site and mesh lab](#3-wireguard-site-to-site-and-mesh-lab) | M | ★★☆ | WireGuard peers, AllowedIPs, routing, nftables NAT, MTU, split DNS |

Recommended order: 1, then 2 or 3. Project 1 gives the tools that you use to debug projects 2 and 3. Projects 2 and 3 are independent.

## Related guides in this repository

- [Networking and addressing guide](../networking-addressing-guide.md) — IP addressing, subnets and routing basics. Read it before project 3.
- [Home network guide for macOS](../home-network-macos-guide.md) — a practical home lab setup. Use it for the lab in projects 1 and 3.
- [Python 3 Networking and Protocols](../programming/python/Python%203%20Networking%20and%20Protocols.md) — sockets and protocols in Python. Use it for project 2 if you choose Python.
- [Network security cheatsheets](../security/network/) — service enumeration and related notes. Use them only on your own lab.
- Security projects that use the network: see [security.md](security.md).

---

## 1. Packet-level debugging lab

**Size:** S · **Difficulty:** ★☆☆ · **Prerequisites:** Basic Linux shell. You know what TCP, DNS and HTTP are. You use `curl` and `dig` at a basic level.

### Description
Build a lab in a Linux VM (Lima, OrbStack, UTM or Multipass). First, capture and read one full HTTPS request: DNS lookup, TCP handshake, TLS 1.3 handshake and HTTP exchange. Then break the network on purpose with `tc netem` (packet loss, latency, reordering, small MTU). For each fault, capture the traffic, find the symptoms in the packets, and write a short diagnosis.

Network engineers and SRE teams do this work every week. A packet capture is the final proof when logs and metrics disagree.

### Why this project is worth it
- You learn what the standard protocols do on the wire. This knowledge removes guesswork from timeouts, resets and slow requests.
- You learn the tools that experts use: `tcpdump`, Wireshark (or `tshark`) and scapy.
- You learn how each fault looks in a capture: retransmissions, zero windows, ICMP "fragmentation needed", slow DNS. You recognise the same pattern later in production.
- You write diagnoses from evidence. This skill is valuable in incident reviews and interviews.

### Suggested tech stack
- Linux VM (Lima, OrbStack, UTM or Multipass) — gives you root access and `tc` without risk to the host.
- `tcpdump` — captures packets in the VM. Wireshark reads the saved `.pcap` file on the Mac.
- Wireshark or `tshark` — filters, "Follow TCP stream", I/O graphs and TCP analysis flags.
- scapy (Python) — builds and sends your own packets.
- `tc qdisc ... netem` — adds loss, delay, reordering and rate limits to an interface.
- `curl`, `dig`, `openssl s_client`, `ping`, `ip`, `ss`.

### Expected outcomes
- A set of `.pcap` files and a short report (one page per fault) in a Git repository.
- A script that applies and removes each fault, so that anyone can repeat the lab.
- At the end you can explain: the TCP three-way handshake and teardown, retransmission and congestion symptoms, what is visible in TLS 1.3 (ClientHello, SNI unless Encrypted Client Hello is used) and what is encrypted, how path MTU discovery works, and why a small MTU fault can break large packets only.

### Plan of actions
1. **[Mandatory]** Create the Linux VM. Install `tcpdump`, `tshark`, `curl`, `dig`, `iproute2` and scapy. — done when `sudo tcpdump -i any -c 5` prints packets.
2. **[Mandatory]** Capture one `curl https://example.com` request into a `.pcap` file. Open it in Wireshark. — done when you can point to the DNS query, SYN, SYN-ACK, ACK, ClientHello, ServerHello and the first TLS Application Data records. (The HTTP data is encrypted until step 4.)
3. **[Mandatory]** Annotate the capture. For each stage, write what the packets show: DNS answer and TTL, round-trip time from the handshake, TLS version and SNI, and the HTTP status (read it from `curl -v` now, or from the decrypted capture after step 4). — done when the notes cover all four stages.
4. **[Mandatory]** Save the TLS session keys with `SSLKEYLOGFILE` (supported by `curl` and browsers). Load the key log in Wireshark. — done when Wireshark shows the decrypted HTTP request.
5. **[Mandatory]** Add 5% packet loss with `tc netem`. Repeat the request and capture it. — done when you find retransmissions in the capture and measure the extra latency.
6. **[Mandatory]** Add 200 ms delay, then packet reordering. Capture each case. Hint: netem reordering works only together with a delay, for example `delay 10ms reorder 25% 50%`. — done when you can tell the three faults apart from the capture alone.
7. **[Mandatory]** Create an MTU black hole. Create three network namespaces (client, router, server) and connect them with two veth pairs. Enable IP forwarding in the router. Set MTU 1280 only on the router end of the router-to-client link, and keep 1500 everywhere else. Do not lower the MTU on the client interface: the client would then advertise a smaller TCP MSS and large transfers would still work. In the router, add an nftables rule in the output hook that drops ICMP type 3 code 4 (IPv4 "fragmentation needed"), because the router creates these messages itself. Serve a 1 MB file from the server with `python3 -m http.server`. — done when a small `curl` works, the 1 MB download stalls, and the capture shows retransmitted full-size segments and no ICMP reply. As a fix, you can propose MSS clamping on the router (`tcp option maxseg size set rt mtu`).
8. **[Mandatory]** Write one diagnosis per fault. Use this form: symptom, evidence (packet numbers), cause, fix. — done when a colleague can follow each diagnosis without the lab.
9. **[Optional]** Use scapy to send a hand-made DNS query and a TCP SYN to your own VM. Read the replies. — done when your script prints the DNS answer.
10. **[Optional]** Ask a friend to apply a hidden fault. Find it with the capture only.

### Pitfalls and tips
- Capture on the right interface. On a VM, `-i any` shows traffic twice in some setups (once per interface). Prefer the named interface.
- The `netem` rules on an interface affect only outgoing packets of that interface. To delay both directions, apply the rule on both ends or on both interfaces. Without this you measure half of the fault.
- Local `curl` to a service on the same host uses the loopback interface. The MTU of loopback is large, so your MTU fault does not appear. Test through network namespaces with a router, as in step 7.
- Do not capture traffic on networks that you do not own. Capture files contain passwords and cookies for plain HTTP. Delete or protect your `.pcap` files.
- Packet offload can show frames larger than the MTU in a capture, on the sending host (TSO/GSO) or on the receiving host (GRO). This is normal. Disable offload with `ethtool -K` when you need exact sizes.
- Always remove the `netem` rules after each test: `tc qdisc del dev <interface> root`.

### Stretch goals
- Add a QUIC and HTTP/3 capture. Compare it with the TCP and TLS trace.
- Add a TCP performance test with `iperf3` under each fault. Plot throughput against loss.

---

## 2. Recursive DNS resolver from scratch

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** One of Go or Python at working level. Basic UDP and TCP sockets. Project 1 is helpful but not required. For Python, see [Python 3 Networking and Protocols](../programming/python/Python%203%20Networking%20and%20Protocols.md).

### Description
Build a recursive DNS resolver. It receives a query, starts at the root servers, follows the referrals through the TLD servers to the authoritative servers, and returns the final answer. It follows CNAME chains, caches answers by TTL, caches negative answers (NXDOMAIN and NODATA), and retries over TCP when a UDP answer is truncated. You encode and decode the DNS wire format yourself. You do not use a DNS library for the protocol.

Resolvers like Unbound, BIND and CoreDNS (inside Kubernetes) do this work. DNS is the most common hidden cause of slow and failing services.

Note: the project needs outbound UDP and TCP on port 53 to the internet. Some corporate, hotel and university networks block it. Test with `dig @198.41.0.4 . NS` (a root server) first. If it fails, use a VPS or another network.

### Why this project is worth it
- You learn the DNS message format: header flags, name compression, question and resource record sections. You understand why it is binary and how pointers work.
- You learn how resolution really works: delegation, glue records, and the difference between recursive and authoritative servers.
- You learn caching rules: TTL, negative caching (RFC 2308), and cache poisoning risks.
- You gain a strong portfolio item. Few developers can explain a full resolution from memory.
- You get practice in network programming: timeouts, retries, parallel queries and robust parsing of untrusted input.

### Suggested tech stack
- Go (standard library `net`, `encoding/binary`) or Python (`socket`, `struct`, `asyncio`) — both are good for byte-level work. Go gives you a single binary and strong concurrency.
- `dig` and `dig +trace` — reference answers. Compare your results with them.
- Wireshark or `tcpdump` — inspect your own packets (see project 1).
- RFC 1034 and RFC 1035 — the base specifications. RFC 2308 describes negative caching. RFC 6891 describes EDNS(0).
- The IANA root hints file (`named.root`) — the list of root server addresses.

### Expected outcomes
- A command `myresolver` that listens on a local UDP port (for example 5300) and answers queries from `dig @127.0.0.1 -p 5300 example.com`. Do not use port 5353: mDNS uses it.
- A trace mode that prints each step: server asked, referral received, final answer.
- A test suite with recorded packets and a fake authoritative server.
- At the end you can explain: the DNS header flags (QR, AA, TC, RD, RA, RCODE), name compression, delegation and glue, CNAME chains, TTL and negative caching, and why UDP answers are limited in size.

### Plan of actions
1. **[Mandatory]** Write the message encoder and decoder for the header, question and A, AAAA, NS, CNAME and SOA records, including name compression on decode. — done when you decode a captured `dig` answer and encode it again to identical bytes (or equal semantics).
2. **[Mandatory]** Write a stub client. Send one query over UDP to a public resolver and print the answer. — done when `myresolver-client example.com A` matches `dig`.
3. **[Mandatory]** Implement iterative resolution. Start from the root hints. Follow NS referrals, use glue when present, and resolve NS names without glue by a sub-query. — done when your trace for `www.example.com` shows root, TLD and authoritative steps like `dig +trace`.
4. **[Mandatory]** Follow CNAME chains. Set a limit on chain length and on referral depth. — done when a name with a two-step CNAME chain resolves, and a loop is rejected with an error.
5. **[Mandatory]** Retry over TCP when the TC flag is set. Add timeouts and try another server on failure. — done when a test with a large answer (for example a name with many TXT records) works.
6. **[Mandatory]** Add the cache. Store records with an expiry time based on TTL. Store negative answers for min(SOA MINIMUM, SOA record TTL), as RFC 2308 says. — done when the second query returns without network traffic and the TTL in the answer counts down.
7. **[Mandatory]** Run a server loop on a local UDP port. Answer clients, and return correct RCODEs (NXDOMAIN, SERVFAIL). — done when `dig @127.0.0.1 -p 5300` works for ten different names. Do not use port 5353; mDNS uses it.
8. **[Mandatory]** Write tests. Use a fake authoritative server on localhost and malformed packets as input. — done when the tests pass and the resolver does not crash on truncated or looping packets.
9. **[Optional]** Resolve queries in parallel and merge identical in-flight queries (request coalescing).
10. **[Optional]** Add DNSSEC checks for one record type, or EDNS(0) with a larger UDP size.

### Pitfalls and tips
- Name compression pointers can form loops. A malicious packet can make a naive decoder run forever. Limit the number of pointer jumps and check that a pointer goes backward.
- Never trust data in a reply. Accept only records that belong to the zone of the server you asked (bailiwick check). Without it, an attacker server can inject records for other names. This is the basis of cache poisoning.
- Check that the reply ID and the question match your query. Use a random ID and a random source port.
- Glue records are needed to avoid a circular dependency. A name like `ns1.example.com` for the zone `example.com` cannot be resolved without its glue.
- Negative answers need the SOA record in the authority section. Use the smaller of the SOA minimum field and the SOA record TTL as the negative TTL.
- Run the resolver only on localhost or your lab network. A public open resolver is abused for DDoS amplification.

### Stretch goals
- Add DNS-over-TLS toward the upstream servers, or serve DoT to local clients.
- Add a blocklist (like Pi-hole) and a query log with latency statistics.

---

## 3. WireGuard site-to-site and mesh lab

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Linux shell, basic IP routing (see [Networking and addressing guide](../networking-addressing-guide.md)), SSH access to a VPS or a second VM. Project 1 helps for debugging.

### Description
Build a private network with WireGuard between three places: your laptop, a cheap VPS with a public IP, and a home network or a VM that acts as a second site. First, connect two peers. Then build a site-to-site link so that devices behind the home gateway can reach the VPS network and the reverse. Last, extend the setup to a mesh. You configure keys, peers, AllowedIPs, routing, NAT and firewall rules with nftables, then solve MTU and DNS problems.

Companies use WireGuard for site-to-site links and remote access. Tailscale and Headscale add key distribution, NAT traversal and access control on top of WireGuard. After this lab you understand what they automate.

### Why this project is worth it
- You learn how a modern VPN works: public key identity, no connection setup visible to the user (the tunnel is silent when idle), UDP transport, and roaming.
- You learn the meaning of AllowedIPs. It is both a routing table and an access-control list. Most WireGuard errors come from it.
- You practise Linux routing and `nftables`: IP forwarding, masquerade (NAT) and a default-drop firewall.
- You see MTU and split DNS problems in a real setup, where they are hard to guess.
- You can compare the manual setup with Tailscale or Headscale and judge when each is the right choice.

### Suggested tech stack
- WireGuard (in the Linux kernel; tools `wg` and `wg-quick`) — the VPN.
- A small VPS with a public IPv4 address — the hub with a stable endpoint.
- A second Linux VM (Lima, OrbStack, UTM or Multipass) or a Raspberry Pi as the "home site" gateway.
- `nftables` — firewall and NAT.
- `systemd-resolved`, `dnsmasq` or `unbound` — split DNS on Linux peers.
- On a macOS laptop: the WireGuard app, or `wireguard-tools` (`wg-quick` with `wireguard-go`). Use `/etc/resolver/lab.internal` for split DNS, and `ping -D -s <size>` instead of `ping -M do` for the MTU test.
- Tailscale or Headscale — comparison step.
- `tcpdump`, `ping`, `iperf3`, `ip route` — verification (see project 1).

### Expected outcomes
- A working three-site WireGuard network with a documented address plan (for example `10.10.0.0/24` for the tunnel).
- Config files and an nftables ruleset in a Git repository. Private keys are not in the repository.
- A table of measurements: MTU, latency and throughput inside and outside the tunnel.
- At the end you can explain: the WireGuard handshake and keys, the role of AllowedIPs, why a hub-and-spoke layout needs forwarding on the hub, how NAT and keepalive work together, and why the tunnel MTU is lower than the link MTU.

### Plan of actions
1. **[Mandatory]** Plan the addresses. Choose a tunnel network and make sure it does not overlap with your home LAN or the VPS network. Write the plan in the README. — done when every peer has a unique tunnel address and a unique LAN range.
2. **[Mandatory]** Generate a key pair on each host with `wg genkey` and `wg pubkey`. Keep the private keys only on their hosts. — done when each host has its own key pair and you share only public keys.
3. **[Mandatory]** Connect the laptop and the VPS with a point-to-point tunnel. Open the UDP port on the VPS firewall. — done when `wg show` reports a recent handshake and `ping` works over the tunnel address.
4. **[Mandatory]** Add the home gateway as a second peer. Enable IP forwarding on the hub. Set AllowedIPs so that each site range routes to the correct peer. — done when a device behind the home gateway pings the VPS and the laptop.
5. **[Mandatory]** Write an nftables ruleset on the hub and the gateway. Use default-drop for forwarding. Add masquerade only where it is needed. — done when only the intended traffic passes and a blocked test (for example SSH from the laptop to a protected host) fails.
6. **[Mandatory]** Set `PersistentKeepalive` for the peer behind NAT. Restart the home router or change its IP. — done when the tunnel recovers by itself.
7. **[Mandatory]** Measure the MTU. Find the largest packet that passes with `ping -M do -s <size>`. Set the interface MTU and compare throughput with `iperf3`. — done when you can name the best MTU for your link and explain the overhead.
8. **[Mandatory]** Configure split DNS. Names in a private zone (for example `lab.internal`) use a resolver in the tunnel. All other names use the normal resolver. — done when both kinds of names resolve on the laptop with the tunnel up.
9. **[Optional]** Add direct tunnels between the laptop and the home gateway to build a full mesh. Keep the hub as a fallback. — done when traffic between these two peers does not pass the hub (check with `tcpdump`).
10. **[Optional]** Build the same network with Tailscale, then with Headscale on the VPS. Compare setup effort, NAT traversal, access control and the data path.

### Pitfalls and tips
- AllowedIPs works as a routing table for outgoing packets and as a source filter for incoming packets. If a peer sends from an address that is not in its AllowedIPs, WireGuard drops the packet without an error. Check this first when a ping fails one way only.
- An identical AllowedIPs range on a second peer removes it from the first peer, and traffic goes to the wrong peer. Overlapping ranges of different lengths are valid: WireGuard uses the longest-prefix match.
- `0.0.0.0/0` in AllowedIPs sends all traffic into the tunnel. `wg-quick` adds policy routing for it. Test this on a VM first, so that you do not lose your SSH access to the VPS.
- WireGuard is silent. It does not answer unknown packets. A closed UDP port, a firewall rule and a wrong key look the same. Use `tcpdump` on UDP port 51820 on both ends to find where packets stop.
- `wg-quick` sets the MTU to the outer link MTU minus 80 bytes (1420 on a 1500 link). The 80 bytes cover the worst case: IPv6 header 40 + UDP 8 + WireGuard 32. Over IPv4 transport the real overhead is 60 bytes. Links with an MTU below 1500 (PPPoE 1492, mobile networks, a tunnel inside another tunnel) need a lower value. A wrong MTU causes the "ping works, large downloads stall" symptom from project 1.
- Never commit private keys or preshared keys. Protect the config files (`chmod 600`).
- Use the lab only on your own devices and networks. Do not expose services through the tunnel without a firewall rule.

### Stretch goals
- Add IPv6 inside the tunnel.
- Add automatic key and peer configuration with a small script or a tool such as Ansible.
- Monitor the tunnels with Prometheus (a WireGuard exporter) and alert on a handshake older than three minutes.
