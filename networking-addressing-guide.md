# Networking & Addressing — A Practical Guide (CCNA Direction)

> **Goal:** Learn IPv4 and IPv6 addressing and subnetting. Use the procedures on real networks and in the CCNA exam.
>
> **How to use this guide:**
> 1. Read one section.
> 2. Do the practice problems for that section.
> 3. Check your answers in the Answer Key at the end.
> 4. Check your answers again with a calculator tool (§8.5).
>
> You get faster only when you practise. Reading alone is not sufficient.

---

## Table of Contents

- [1. Networking Foundations](#1-networking-foundations)
  - [1.1 Layers](#11-the-layers-that-use-addresses)
  - [1.2 Encapsulation](#12-encapsulation)
  - [1.3 MAC vs IP](#13-mac-address-and-ip-address)
- [2. IPv4 Addressing Fundamentals](#2-ipv4-addressing-fundamentals)
  - [2.1 Binary conversion](#21-binary-conversion)
  - [2.2 Network/host part](#22-network-part-and-host-part)
  - [2.3 Classes](#23-address-classes-obsolete-but-on-the-ccna-exam)
  - [2.4 Special addresses](#24-special-and-reserved-addresses)
- [3. Subnet Masks & CIDR](#3-subnet-masks--cidr)
  - [3.1 Mask function](#31-the-function-of-the-mask)
  - [3.2 Bitwise AND](#32-find-the-network-address-with-a-bitwise-and)
  - [3.3 CIDR notation](#33-cidr-notation)
  - [3.4 Block size](#34-block-size)
- [4. Subnetting Procedure](#4-subnetting-procedure)
  - [4.1 The 5-step procedure](#41-the-5-step-procedure)
  - [4.2 Example /27](#42-example--27)
  - [4.3 Other octets](#43-interesting-octet-in-a-different-position)
  - [4.4 Subnets and hosts](#44-calculate-the-number-of-subnets-and-hosts)
  - [4.5 Practice](#45-practice-problems)
- [5. VLSM & Route Summarization](#5-vlsm--route-summarization)
  - [5.1 Problem](#51-the-problem-that-vlsm-solves)
  - [5.2 Procedure](#52-vlsm-procedure)
  - [5.3 Example](#53-vlsm-example)
  - [5.4 Summarization](#54-route-summarization)
- [6. IPv6 Addressing](#6-ipv6-addressing)
  - [6.1 Notation](#61-format-and-notation)
  - [6.2 Structure](#62-address-structure)
  - [6.3 Types](#63-address-types)
  - [6.4 Getting an address](#64-how-a-host-gets-an-ipv6-address)
  - [6.5 NDP](#65-neighbor-discovery-ndp--no-arp-in-ipv6)
  - [6.6 Practice](#66-practice)
- [7. Addressing in Practice](#7-addressing-in-practice)
  - [7.1 DHCP](#71-dhcp--automatic-ipv4-addressing)
  - [7.2 DNS](#72-dns--names-to-addresses)
  - [7.3 ARP](#73-arp--ipv4-address-to-mac-address)
  - [7.4 Default gateway](#74-default-gateway)
  - [7.5 Forwarding](#75-router-forwarding-decision)
  - [7.6 NAT/PAT/CGNAT](#76-nat-pat-and-carrier-grade-nat)
  - [7.7 Commands](#77-commands-to-examine-addressing)
- [8. Practice & Mastery](#8-practice--mastery)
  - [8.1 Drill](#81-subnetting-drill)
  - [8.2 Design problems](#82-design-problems)
  - [8.3 Frequent mistakes](#83-frequent-mistakes)
  - [8.4 Study plan](#84-study-plan)
  - [8.5 Check tools](#85-tools-to-check-your-answers)
- [9. Quick-Reference Cheat Sheet](#9-quick-reference-cheat-sheet)
- [10. Answer Key](#answer-key)

---

## 1. Networking Foundations

### 1.1 The layers that use addresses

Two models describe how data moves through a network:

- **OSI model** — 7 layers. It is a reference model. Engineers and the CCNA exam use its layer numbers to identify a function or a problem (for example, "a Layer 2 problem").
- **TCP/IP model** — 4 layers. It describes the protocols that real networks use (IP, TCP, UDP).

For addressing, three layers are important:

| OSI Layer | Name | Address | Device |
|-----------|------|---------|--------|
| 4 | Transport | Port number (TCP/UDP) | Firewall, host |
| 3 | **Network** | **IP address** | Router |
| 2 | **Data Link** | **MAC address** | Switch |

- Layer 3 (IP) moves a packet from the source host to the destination host, through all routers between them.
- Layer 2 (MAC) moves a frame across one local network only: from one host or router to the next host or router. The frame can go through switches, but not through a router.

### 1.2 Encapsulation

When a host sends data, each layer adds its header. Each layer uses a different name for the data unit:

| Layer | Data unit | Header contains |
|-------|-----------|-----------------|
| Transport | Segment (TCP) or datagram (UDP) | Source and destination ports |
| Network | Packet | Source and destination IP addresses |
| Data Link | Frame | Source and destination MAC addresses |
| Physical | Bits | — |

The receiving host removes the headers in the opposite sequence (de-encapsulation).

### 1.3 MAC address and IP address

| | MAC address | IP address |
|---|-------------|------------|
| Layer | 2 (Data Link) | 3 (Network) |
| Length | 48 bits, hex: `00:1A:2B:3C:4D:5E` | 32 bits (IPv4) or 128 bits (IPv6) |
| Scope | One local network (to the next router) | End to end, across networks |
| Source | Set by the manufacturer, the OS, or the hypervisor (see note) | Manual configuration, DHCP, or SLAAC |
| Changes at each router? | **Yes.** Each router writes new MAC addresses. | **No**, unless NAT is in the path (§7.6). |

**Note — random MAC addresses:** iOS, Android, Windows, and macOS use a random MAC address on Wi-Fi networks by default. Virtual machines get a MAC address from the hypervisor. Thus, one physical device can show different MAC addresses on different networks. This affects DHCP reservations and MAC address filters.

**Why a host needs two addresses:** neither address can do the whole job alone.
- **The MAC address cannot cross networks.** It has no location information, so a router cannot tell from it where a device is. The IP address can: part of it identifies the network that the host is in (§2.2), so routers can find a path to that network.
- **The IP address cannot deliver a frame on the local network.** Network cards and switches send and accept frames by MAC address only. Thus, at each step, the sender must find the MAC address of the next device (with ARP, §7.3).

Result: the IP address gives the final destination and stays the same for the whole path. The MAC address gives the next hop and changes at each router.

---

## 2. IPv4 Addressing Fundamentals

### 2.1 Binary conversion

An IPv4 address has 32 bits. It is written as four 8-bit **octets** in dotted-decimal notation: `192.168.1.10`. The value of each octet is from 0 to 255.

Learn the bit values of one octet:

```
Bit position:   1    2    3    4    5    6    7    8
Value:        128   64   32   16    8    4    2    1
```

**To convert decimal to binary:**
1. Start at the bit value 128.
2. If the bit value is less than or equal to the remainder, write 1 and subtract the bit value.
3. If the bit value is more than the remainder, write 0.
4. Do steps 2–3 for each bit value, from left to right.

Example — convert **200**:
```
200 − 128 = 72   → 1
 72 −  64 =  8   → 1
  8 <  32        → 0
  8 <  16        → 0
  8 −   8 =  0   → 1
  0              → 0 0 0
Result: 11001000
```

**To convert binary to decimal:** add the bit values of all bits that are 1.
`10101100` = 128 + 32 + 8 + 4 = **172**.

> **Practice:** Convert 10, 63, 100, 127, 128, 192, 224, 240, and 255. Do this each day until you can do it without paper. All subnetting calculations use this skill.

### 2.2 Network part and host part

Each IPv4 address has two parts:

- **Network part** — identifies the subnet. All hosts in the subnet have the same network part.
- **Host part** — identifies one host in the subnet. Each host has a different host part.

The subnet mask sets the boundary between the two parts (§3).

### 2.3 Address classes (obsolete, but on the CCNA exam)

Before 1993, the first octet set the class and the default mask. Real networks do not use classes now; they use CIDR (§3). The CCNA exam still asks about classes.

| Class | First octet | Default mask | Leading bits | Use |
|-------|-------------|--------------|--------------|-----|
| A | 1–126 | /8 (255.0.0.0) | 0 | Unicast |
| B | 128–191 | /16 (255.255.0.0) | 10 | Unicast |
| C | 192–223 | /24 (255.255.255.0) | 110 | Unicast |
| D | 224–239 | — | 1110 | Multicast |
| E | 240–255 | — | 1111 | Reserved |

The first octets 0 and 127 have the leading bit 0, thus they are Class A by definition. But they are reserved: 0 for "this network" and 127 for loopback (§2.4). Thus, the table shows Class A as 1–126.

### 2.4 Special and reserved addresses

| Range | Name | Purpose |
|-------|------|---------|
| `10.0.0.0/8` (10.0.0.0–10.255.255.255) | Private (RFC 1918) | Internal networks. Internet routers do not route these addresses. |
| `172.16.0.0/12` (172.16.0.0–172.31.255.255) | Private (RFC 1918) | Internal networks. **`172.32.x.x` is not private.** |
| `192.168.0.0/16` (192.168.0.0–192.168.255.255) | Private (RFC 1918) | Internal networks (home and office) |
| `100.64.0.0/10` (100.64.0.0–100.127.255.255) | Shared address space (RFC 6598) | ISP carrier-grade NAT (§7.6). Tailscale also uses it. |
| `127.0.0.0/8` | Loopback | `127.0.0.1` = this host (localhost) |
| `169.254.0.0/16` | Link-local (APIPA) | The host assigns this address to itself when it gets no reply from DHCP |
| `224.0.0.0/4` | Multicast | One sender to a group of receivers (OSPF, mDNS) |
| `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24` | Documentation (RFC 5737) | Use these in examples and documents. Never configure them on real networks. |
| `0.0.0.0` | Unspecified address | "No address yet". A DHCP client uses it as the source address of its Discover and Request messages, before it has an address. |
| `0.0.0.0/0` | Default route | The route that matches all destinations |
| `255.255.255.255` | Limited broadcast | All hosts on the local link. Routers do not forward it. |
| Last address of a subnet, for example `192.168.1.255` in `192.168.1.0/24` | Directed broadcast | All hosts in that subnet. Cisco routers do not forward it by default. |

Internet routers do not route private addresses. Thus, many networks can use the same private addresses at the same time without a conflict. To send traffic to the internet, a host with a private address needs a router that translates the private address to a public address with NAT (§7.6).

---

## 3. Subnet Masks & CIDR

### 3.1 The function of the mask

A subnet mask has 32 bits: a continuous row of 1s, then a continuous row of 0s.
- The 1s mark the network part.
- The 0s mark the host part.

```
IP:    192.168.1.10   = 11000000.10101000.00000001.00001010
Mask:  255.255.255.0  = 11111111.11111111.11111111.00000000
                         └─────── network ───────┘└─ host ─┘
```

### 3.2 Find the network address with a bitwise AND

To find the network address, do a bitwise AND of the IP address and the mask. The AND rule: 1 AND 1 = 1. All other combinations = 0.

```
IP:      11000000.10101000.00000001.00001010   (192.168.1.10)
Mask:    11111111.11111111.11111111.00000000   (/24)
AND:     11000000.10101000.00000001.00000000   = 192.168.1.0  ← network address
```

A host does this calculation before it sends each packet:
1. It does a bitwise AND of the destination address and **its own** mask.
2. It compares the result with its own network address.
3. If the two are the same, the destination is in the same subnet. The host sends the packet directly. If not, the host sends the packet to the default gateway (§7.4).

### 3.3 CIDR notation

CIDR (Classless Inter-Domain Routing) writes the mask as the number of 1 bits: `/24` = 24 bits set to 1. CIDR does not use address classes.

**CIDR-to-mask table (learn the /24–/30 rows):**

| CIDR | Mask | Host bits | Total addresses | Usable hosts |
|------|------|-----------|-----------------|--------------|
| /24 | 255.255.255.0 | 8 | 256 | 254 |
| /25 | 255.255.255.128 | 7 | 128 | 126 |
| /26 | 255.255.255.192 | 6 | 64 | 62 |
| /27 | 255.255.255.224 | 5 | 32 | 30 |
| /28 | 255.255.255.240 | 4 | 16 | 14 |
| /29 | 255.255.255.248 | 3 | 8 | 6 |
| /30 | 255.255.255.252 | 2 | 4 | 2 |
| /31 | 255.255.255.254 | 1 | 2 | 2 (point-to-point only) |
| /32 | 255.255.255.255 | 0 | 1 | 1 (one host: loopback or host route) |

**/31 (RFC 3021):** Use /31 on point-to-point links between two routers. A /31 has no network address and no broadcast address. Cisco IOS, Juniper, and Linux support /31.

**Formulas:**
- Total addresses = 2^(host bits)
- Usable hosts = 2^(host bits) − 2. You cannot assign the network address and the broadcast address to a host.
- Number of subnets when you borrow *n* bits = 2^n

**Note — old books:** Some old books use 2^n − 2 for the number of subnets. They do not use the first and the last subnet. Modern devices use all subnets (on Cisco IOS, `ip subnet-zero` is on by default since IOS 12.0). Use 2^n.

### 3.4 Block size

The block size is the distance between the start of two adjacent subnets, in the interesting octet.

**Block size = 256 − (mask value in the interesting octet)**

The **interesting octet** is the octet where the mask changes from 1s to 0s.

Example: /26 → mask in the 4th octet = 192 → block size = 256 − 192 = **64**. The subnets start at `.0`, `.64`, `.128`, and `.192`.

---

## 4. Subnetting Procedure

Use this procedure to find the network address, the broadcast address, and the usable host range of an IP address.

### 4.1 The 5-step procedure

Example: `10.0.5.130/26`

**Step 1 — Find the interesting octet and its mask value.**
/26 = `255.255.255.192`. The interesting octet is the 4th octet. Its mask value is 192.

**Step 2 — Calculate the block size.**
256 − 192 = 64.

**Step 3 — List the subnet boundaries.**
Write the multiples of the block size: 0, 64, 128, 192.

**Step 4 — Find the network address.**
The **host value** is the value of the interesting octet in the IP address: here, 130. Find the largest boundary that is less than or equal to the host value. 130 is between 128 and 191. The network address is **10.0.5.128**.

Fast method: network value = floor(host value ÷ block size) × block size.
130 ÷ 64 = 2 (ignore the remainder). 2 × 64 = **128**.

**Step 5 — Find the broadcast address and the host range.**
- Broadcast address = next boundary − 1 = 192 − 1 = **10.0.5.191**
- First usable host = network address + 1 = **10.0.5.129**
- Last usable host = broadcast address − 1 = **10.0.5.190**

```
Network:    10.0.5.128
First host: 10.0.5.129
Last host:  10.0.5.190
Broadcast:  10.0.5.191
```

### 4.2 Example — /27

Find the values for `172.16.20.200/27`:

1. Interesting octet = 4th. Mask value = 224.
2. Block size = 256 − 224 = **32**.
3. Boundaries: 0, 32, 64, 96, 128, 160, 192, 224.
4. 200 ÷ 32 = 6. 6 × 32 = **192**. Network address = `172.16.20.192`.
5. Broadcast address = 224 − 1 = `172.16.20.223`. Host range = `172.16.20.193`–`172.16.20.222`.

### 4.3 Interesting octet in a different position

The interesting octet is not always the 4th octet:

| Prefix length | Interesting octet |
|---------------|-------------------|
| /1 – /8 | 1st |
| /9 – /16 | 2nd |
| /17 – /24 | 3rd |
| /25 – /32 | 4th |

For /8, /16, /24, and /32, the mask value in the interesting octet is 255. Thus, the block size is 1, the network value is the same as the host value, and all octets after the interesting octet are host bits.

**Rules for the other octets:**
- Octets before the interesting octet (mask 255): copy them from the IP address.
- Octets after the interesting octet (mask 0): set them to 0 in the network address and to 255 in the broadcast address.

Example: `172.16.70.5/18`
- /18 = `255.255.192.0`. Interesting octet = 3rd. Block size = 256 − 192 = 64.
- 70 ÷ 64 = 1. 1 × 64 = 64.
- Network address = `172.16.64.0`. Broadcast address = `172.16.127.255`.
- Host range = `172.16.64.1`–`172.16.127.254`.

### 4.4 Calculate the number of subnets and hosts

When you make subnets, you move host bits into the network part ("borrow" bits). From /24 to /26, you borrow 2 bits:

- Subnets = 2² = **4**
- Usable hosts in each subnet = 2⁶ − 2 = **62**

**Design by number of subnets:** You need 6 subnets from `192.168.1.0/24`.
1. Find the smallest *n* where 2^n ≥ 6. 2³ = 8, thus *n* = 3.
2. Add *n* to the prefix length: /24 + 3 = **/27**.
3. Check the hosts: 2⁵ − 2 = 30 usable hosts in each subnet.

**Design by number of hosts:** You need 50 hosts in each subnet.
1. Find the smallest *h* where 2^h − 2 ≥ 50. 2⁶ − 2 = 62, thus *h* = 6.
2. Prefix length = 32 − 6 = **/26**.

### 4.5 Practice problems

For problems 1–3, find the network address, the broadcast address, and the first and last usable hosts:
1. `192.168.10.75/28`
2. `10.1.1.200/25`
3. `172.20.0.0/22`
4. Design: You need **50 hosts in each subnet** from a /24. Which mask do you use?
5. Design: You need **14 subnets** from `192.168.5.0/24`. Which mask do you use? How many usable hosts does each subnet have?

---

## 5. VLSM & Route Summarization

### 5.1 The problem that VLSM solves

If all subnets use the same mask, you waste addresses. A point-to-point link between two routers needs 2 addresses. If you divide a /24 into /26 subnets, that link gets 62 usable addresses and uses only 2.

**VLSM (Variable Length Subnet Masking)** lets you use a different mask for each subnet. Each subnet gets only the size that it needs.

### 5.2 VLSM procedure

1. List all subnets and the number of hosts that each subnet needs.
2. Sort the list from the largest number of hosts to the smallest.
3. For each subnet, select the smallest mask that has sufficient usable hosts.
4. Assign the first subnet at the start of the address block.
5. Assign each subsequent subnet at the next free address after the previous subnet. Because the list is sorted from largest to smallest, this address is always a multiple of the block size of the subnet.

**Always assign the largest subnets first.** If you assign small subnets first, the free space breaks into small pieces. Then a large subnet cannot fit, because each subnet must start on a multiple of its block size.

### 5.3 VLSM example

You have `192.168.1.0/24`. You need these subnets:
- LAN A: 100 hosts
- LAN B: 50 hosts
- LAN C: 25 hosts
- WAN link 1: 2 hosts
- WAN link 2: 2 hosts

| Subnet | Hosts needed | Mask (usable hosts) | Size | Network | Host range | Broadcast |
|--------|-------------|---------------------|------|---------|------------|-----------|
| LAN A | 100 | /25 (126) | 128 | 192.168.1.0 | .1–.126 | .127 |
| LAN B | 50 | /26 (62) | 64 | 192.168.1.128 | .129–.190 | .191 |
| LAN C | 25 | /27 (30) | 32 | 192.168.1.192 | .193–.222 | .223 |
| WAN 1 | 2 | /30 (2) | 4 | 192.168.1.224 | .225–.226 | .227 |
| WAN 2 | 2 | /30 (2) | 4 | 192.168.1.228 | .229–.230 | .231 |

Each subnet starts at the address after the previous broadcast address. There are no gaps and no overlaps. The range `192.168.1.232`–`192.168.1.255` is free for future subnets.

If your routers support /31, you can use /31 for WAN 1 and WAN 2. Each link then uses 2 addresses, not 4.

### 5.4 Route summarization

Route summarization combines adjacent networks into one route. Routers then have fewer entries in their routing tables.

**Procedure:**
1. Write the interesting octet of each network in binary.
2. Count the leading bits that are the same in all networks.
3. The summary prefix length = the bits in the octets before + the bits from step 2.
4. Keep the common bits and set all bits after them to 0. The result is the summary network address. It is the same as the first network only if the first network is on a boundary of the summary block.

Example — summarize these four networks:
```
192.168.0.0/24  → 3rd octet = 00000000
192.168.1.0/24  → 3rd octet = 00000001
192.168.2.0/24  → 3rd octet = 00000010
192.168.3.0/24  → 3rd octet = 00000011
```
The first 6 bits of the 3rd octet are the same. 16 + 6 = 22. Summary route: **`192.168.0.0/22`**.

**Fast method (use with care):** If you combine 2^n networks, subtract *n* from the prefix length. 4 networks = 2² → /24 − 2 = /22.

This fast method works only if both of these conditions are true:
- The number of networks is a power of 2 (2, 4, 8, 16, ...).
- The value of the first network in the interesting octet is a multiple of the number of networks.

**Example where the fast method fails:** `10.1.5.0/24`, `10.1.6.0/24`, `10.1.7.0/24`, `10.1.8.0/24`.
- There are 4 networks, but 5 is not a multiple of 4.
- The fast method gives `10.1.4.0/22`. This route covers 10.1.4.0–10.1.7.255. It does not include 10.1.8.0. It includes 10.1.4.0, which is not in the list. Thus, it is not correct.
- The smallest single route that includes all four networks is `10.1.0.0/20` (10.1.0.0–10.1.15.255). It also includes 12 networks that are not in the list.
- An exact summary needs three routes: `10.1.5.0/24`, `10.1.6.0/23`, and `10.1.8.0/24`.

Select the exact routes or the larger /20 route. The /20 route also sends traffic for the 12 extra networks to this router. Use the /20 route only if the extra networks are not in use, or are also behind this router.

---

## 6. IPv6 Addressing

IANA assigned the last free IPv4 blocks in February 2011. IPv6 uses **128-bit** addresses, approximately 3.4 × 10³⁸ addresses. IPv6 has no broadcast address. Thus, you do not subtract 2 when you calculate usable addresses.

### 6.1 Format and notation

An IPv6 address is written as **eight groups of four hex digits**, separated by colons:
```
2001:0db8:0000:0000:0000:ff00:0042:8329
```

**Rules to make the address shorter (RFC 5952):**
1. Remove the leading zeros in each group: `0db8` → `db8`, `0000` → `0`, `0042` → `42`.
2. Replace the longest row of all-zero groups with `::`. You can use `::` **one time only** in an address.
3. If two rows of zero groups have the same length, replace the first row.
4. Do not use `::` for one zero group. Write `0`.
5. Write hex letters in lowercase.

```
2001:0db8:0000:0000:0000:ff00:0042:8329
2001:db8:0:0:0:ff00:42:8329        (rule 1)
2001:db8::ff00:42:8329             (rule 2)
```

You can use `::` one time only because a second `::` makes the address ambiguous. The reader cannot know how many zero groups each `::` replaces.

**To expand an address:** count the groups that you can see. The `::` replaces (8 − that number) groups of `0000`.

### 6.2 Address structure

A global unicast address has three parts:

```
2001:0db8:1234 : 5678 : 9abc:def0:1234:5678
└─ /48 prefix ─┘ └ 16 ┘ └──── interface ID (64 bits) ────┘
   (from ISP)   subnet ID       (host part)
```

| Part | Length | Owner |
|------|--------|-------|
| Global routing prefix | Usually /48 to /60 | Assigned by the ISP or the RIR |
| Subnet ID | The bits between the prefix and /64 | You assign it |
| Interface ID | 64 bits | The host (SLAAC, DHCPv6, or manual) |

**Prefix sizes that ISPs assign:**
- Business customers: usually /48.
- Home customers: usually /56. Some ISPs assign /60 or only one /64.
- Use **/64** for each LAN subnet. SLAAC works only with /64. (Links between two routers can use /127, RFC 6164.)

**Number of /64 subnets:**

| Prefix from ISP | Subnet ID bits | /64 subnets |
|-----------------|----------------|-------------|
| /48 | 16 | 65,536 |
| /56 | 8 | 256 |
| /60 | 4 | 16 |
| /64 | 0 | 1 |

**To make /64 subnets from a /48:** increase the 4th group in hex.
```
2001:db8:1234:0::/64     (written 2001:db8:1234::/64)
2001:db8:1234:1::/64
2001:db8:1234:2::/64
...
2001:db8:1234:a::/64     (after 9 comes a, in hex)
```

### 6.3 Address types

| Type | Prefix | Purpose |
|------|--------|---------|
| Global unicast | `2000::/3` | Public addresses. Internet routers forward them. |
| Unique local (ULA) | `fd00::/8` | Private addresses, like RFC 1918. The next 40 bits must be a random Global ID. (The ULA block is `fc00::/7`, but only the `fd00::/8` half is defined for use.) |
| Link-local | `fe80::/10` (in use: `fe80::/64`) | Valid on one link only. Each IPv6 interface makes one automatically. Routing protocols use it as the next hop. |
| Multicast | `ff00::/8` | One sender to a group. `ff02::1` = all nodes on the link. `ff02::2` = all routers on the link. |
| Loopback | `::1` | This host, like `127.0.0.1` |
| Unspecified | `::` | No address yet |
| Documentation | `2001:db8::/32` | Use in examples. Never configure on real networks. |

### 6.4 How a host gets an IPv6 address

**SLAAC (Stateless Address Autoconfiguration):**
1. The router sends a Router Advertisement (RA). The RA contains the /64 prefix. The host uses the source address of the RA (the link-local address of the router) as its default gateway.
2. The host makes the interface ID and adds it to the prefix.
3. The host gets the DNS server addresses from the RDNSS option in the RA.

**DHCPv6:**
- Stateless DHCPv6 gives DNS servers and other options. SLAAC gives the address.
- Stateful DHCPv6 gives the address, like DHCP for IPv4.
- **Android does not support stateful DHCPv6.** If your network has Android devices, enable SLAAC.

**How the host makes the interface ID:**

| Method | Result | Used by |
|--------|--------|---------|
| EUI-64 | The interface ID comes from the MAC address. | Cisco routers (`ipv6 address ... eui-64`). On the CCNA exam. |
| Stable random (RFC 7217) | A random value. It does not change on the same network. | Modern Windows, macOS, Linux, iOS, Android |
| Temporary (RFC 8981) | A random value. It changes approximately each day. The host uses it for outgoing connections. | Modern Windows, macOS, Linux, iOS, Android |

Thus, a modern host usually has more than one IPv6 address on each interface: a link-local address, a stable global address, and one or more temporary global addresses. This is normal.

**EUI-64 procedure.** Example MAC address: `00:1A:2B:3C:4D:5E`.
1. Divide the MAC address into two halves: `00:1A:2B` and `3C:4D:5E`.
2. Put `FF:FE` between the halves: `00:1A:2B:FF:FE:3C:4D:5E`.
3. Invert the 7th bit of the first byte: `00` (00000000) → `02` (00000010).
4. Result: interface ID = `021a:2bff:fe3c:4d5e`.

### 6.5 Neighbor Discovery (NDP) — no ARP in IPv6

IPv6 does not use ARP. It uses NDP (ICMPv6) messages:

| NDP message | Function | IPv4 equivalent |
|-------------|----------|-----------------|
| Neighbor Solicitation (NS) | "Which MAC address has this IPv6 address?" | ARP request |
| Neighbor Advertisement (NA) | "This is my MAC address." | ARP reply |
| Router Solicitation (RS) | "Routers, send me your RA." | — |
| Router Advertisement (RA) | Prefix, default gateway, DNS servers | Part of DHCP |

**Do not block all ICMPv6 on a firewall.** If you block NDP, IPv6 stops on that link.

### 6.6 Practice

1. Make this address shorter: `2001:0db8:0000:0000:0abc:0000:0000:1234`
2. Expand: `fe80::1`
3. How many /64 subnets are in a /56?
4. Prefix `2001:db8:1:1::/64`, MAC address `00:50:56:AB:CD:EF`. Find the EUI-64 address.

---

## 7. Addressing in Practice

### 7.1 DHCP — automatic IPv4 addressing

**DHCP (Dynamic Host Configuration Protocol)** gives a host its IP address, subnet mask, default gateway, and DNS servers. DHCP uses UDP port 67 (server) and UDP port 68 (client).

The DHCP sequence has four messages (**DORA**):

1. **Discover** — The client sends a broadcast to find DHCP servers.
2. **Offer** — A server offers an address.
3. **Request** — The client asks for the offered address. This message is a broadcast, so that all other servers know which offer the client accepted.
4. **Acknowledge** — The server confirms the lease.

**Lease renewal:** The client tries to renew the lease when 50% of the lease time has passed. It sends a unicast Request to the same server.

**DHCP relay — a missing relay is a frequent cause of DHCP failures:** Routers do not forward broadcasts. If the DHCP server is on a different subnet, the Discover does not get to the server. Configure a DHCP relay on the router interface that connects to the clients:

```
interface GigabitEthernet0/1
 ip address 192.168.10.1 255.255.255.0
 ip helper-address 10.0.0.5
```

The router then sends the DHCP broadcasts of the clients to `10.0.0.5` as unicast packets.

**Troubleshooting:** If a host has an address in `169.254.0.0/16`, it did not get a reply from a DHCP server. Examine the cable, the VLAN, the DHCP relay configuration, and the free addresses in the DHCP pool on the server.

### 7.2 DNS — names to addresses

**DNS (Domain Name System)** finds the IP address for a name, for example `example.com`.

1. The host sends the query to its configured DNS server (the recursive resolver).
2. If the resolver has the answer in its cache, it sends the answer immediately.
3. If not, the resolver queries the root servers, then the TLD servers (`.com`), then the authoritative server for the domain.
4. The resolver keeps the answer in its cache for the TTL (time to live) of the record.

**Record types that you must know:**

| Record | Contains |
|--------|----------|
| A | IPv4 address |
| AAAA | IPv6 address |
| CNAME | Alias to a different name |
| PTR | Name for an IP address (reverse lookup) |
| MX | Mail server |

Commands:
```
dig example.com              # A record
dig AAAA example.com         # IPv6 address
dig +trace example.com       # Show each step from the root servers
nslookup example.com         # Windows and macOS
```

### 7.3 ARP — IPv4 address to MAC address

A host must know the MAC address of the next hop (the destination host, or the router if the destination is in a different subnet) before it can send a frame. **ARP (Address Resolution Protocol)** finds that MAC address:

1. The host sends an ARP request as a broadcast: "Which host has `192.168.1.20`?"
2. The host with that address sends an ARP reply with its MAC address.
3. The host keeps the result in its ARP cache.

If the destination is on a different subnet, the host does not send ARP for the destination. It sends ARP for the **default gateway**.

For IPv6, NDP does this function (§6.5).

### 7.4 Default gateway

The **default gateway** is the router address that a host uses for all destinations outside its subnet.

Before the host sends each packet, it does a bitwise AND with its own mask (§3.2):
- If the destination is in the same subnet: the host sends ARP for the destination and sends the frame directly.
- If the destination is in a different subnet: the host sends the frame to the default gateway. The router forwards the packet.

**Troubleshooting:** If a host can communicate with local hosts but not with remote hosts, examine the default gateway and the subnet mask on the host.

### 7.5 Router forwarding decision

A router compares the destination address with all routes in its routing table. It uses the route with the **longest prefix match**.

Example routing table:
```
10.0.0.0/8       via 192.168.1.1
10.1.0.0/16      via 192.168.1.2
10.1.5.0/24      via 192.168.1.3
0.0.0.0/0        via 203.0.113.1
```

- Destination `10.1.5.7` matches all four routes. The router uses `10.1.5.0/24` (longest prefix).
- Destination `10.2.0.1` matches `10.0.0.0/8` and `0.0.0.0/0`. The router uses `10.0.0.0/8`.
- Destination `8.8.8.8` matches only the default route.
- If no route matches and there is no default route, the router drops the packet.

### 7.6 NAT, PAT, and carrier-grade NAT

**NAT (Network Address Translation)** changes the private source address to a public address when a packet goes from the internal network to the internet. For the reply packets, the router changes the public destination address back to the private address.

**PAT (Port Address Translation, also "NAT overload")** is the most frequent type of NAT. Many internal hosts use one public address. The router uses a different source port for each connection. Home routers use PAT.

**Carrier-grade NAT (CGNAT):** Many ISPs do not give each customer a public IPv4 address. The ISP gives an address from `100.64.0.0/10` and does a second NAT in its own network.

**How to find CGNAT:** Look at the WAN address on your router.
- If it is in `100.64.0.0`–`100.127.255.255`, your ISP uses CGNAT.
- If it is a private address (RFC 1918), there is a second NAT router in front of your router (double NAT).

**Effect of CGNAT:** Port forwarding on your router does not work. Hosts on the internet cannot start connections to your network over IPv4. Use IPv6, a tunnel service that gives you a public address or a relay, or ask the ISP for a public IPv4 address.

### 7.7 Commands to examine addressing

| Task | Linux | macOS | Windows | Cisco IOS |
|------|-------|-------|---------|-----------|
| Show addresses | `ip -br addr` | `ifconfig` | `ipconfig /all` | `show ip interface brief` |
| Show routes | `ip route` | `netstat -rn` | `route print` | `show ip route` |
| Show ARP cache | `ip neigh` | `arp -a` | `arp -a` | `show arp` |
| Show IPv6 addresses | `ip -6 addr` | `ifconfig` | `ipconfig` | `show ipv6 interface brief` |
| Show IPv6 neighbors | `ip -6 neigh` | `ndp -a` | `netsh interface ipv6 show neighbors` | `show ipv6 neighbors` |
| Release and renew DHCP | NetworkManager: `nmcli device disconnect eth0`, then `nmcli device connect eth0` | `sudo ipconfig set en0 DHCP` | `ipconfig /release` then `ipconfig /renew` | — |

---

## 8. Practice & Mastery

### 8.1 Subnetting drill

Find the network address, the broadcast address, and the usable host range:
1. `192.168.100.37/29`
2. `10.10.10.10/30`
3. `172.16.128.55/20`
4. `192.168.1.222/26`
5. `100.64.5.5/23` — Which address range is this? Who uses it?

### 8.2 Design problems

6. From `192.168.50.0/24`, make subnets with **at least 30 usable hosts each**. What is the maximum number of subnets? Which mask do you use?
7. VLSM: From `10.0.0.0/24`, assign subnets for 60 hosts, 28 hosts, 12 hosts, and two WAN links (/30). Give the network address of each subnet.
8. Summarize `10.1.4.0/24`, `10.1.5.0/24`, `10.1.6.0/24`, and `10.1.7.0/24` into one route.
9. A host has the address `192.168.1.130/25` and the default gateway `192.168.1.1`. The host cannot communicate with remote networks. Find the problem.

### 8.3 Frequent mistakes

- **You forget to subtract 2.** You cannot assign the network address and the broadcast address to a host. Exceptions: /31 and /32.
- **You use the wrong interesting octet.** /1–/8 = 1st octet. /9–/16 = 2nd octet. /17–/24 = 3rd octet. /25–/32 = 4th octet.
- **Your broadcast address is one too high.** The broadcast address = next boundary − 1. It is not the next boundary.
- **You assign VLSM subnets in the wrong sequence.** Assign the largest subnets first.
- **You use `::` two times in an IPv6 address.** This is not permitted.
- **You count 4 usable hosts in a /30.** A /30 has 4 addresses but only 2 usable hosts.
- **You think that `172.32.x.x` is private.** The private range ends at `172.31.255.255`.
- **You use 2^n − 2 for the number of subnets.** That rule comes from old books. Use 2^n.

### 8.4 Study plan

| Week | Tasks | Target |
|------|-------|--------|
| 1 | Binary conversion. Learn the /24–/30 table. | Convert any octet in less than 5 seconds. |
| 2 | Use the 5-step procedure on 20 problems each day. | Correct answer in less than 60 seconds. |
| 3 | VLSM designs and summarization. Make an address plan for an imaginary company with 3 sites. | No overlaps. Each subnet uses the smallest prefix that has sufficient usable hosts. |
| 4 | IPv6 notation, IPv6 subnets, and EUI-64. Mix all problem types. | Any IPv4 subnetting problem in less than 30 seconds. |

After week 4, do the drills in this guide again, without notes. Do this again after one more week.

### 8.5 Tools to check your answers

Use these tools to check your answers. Do not use them to get the answers.

**Python (installed on most systems):**
```
python3 -c "import ipaddress as i; n=i.ip_network('10.0.5.130/26', strict=False); print(n.network_address, n.broadcast_address, n.num_addresses)"
```
Output: `10.0.5.128 10.0.5.191 64`

**ipcalc** (Linux packages; on macOS: `brew install ipcalc`):
```
ipcalc 10.0.5.130/26
```

**sipcalc** — also supports IPv6:
```
sipcalc 2001:db8:1234::/48
```

To get random practice problems, use a random-number generator for the IP address and the prefix length. Then check your answer with Python.

---

## 9. Quick-Reference Cheat Sheet

**Bit values (one octet):** `128 64 32 16 8 4 2 1`

**Powers of 2:** 2¹=2, 2²=4, 2³=8, 2⁴=16, 2⁵=32, 2⁶=64, 2⁷=128, 2⁸=256

**Mask and block size (4th octet):**

| CIDR | Mask octet | Block | Usable hosts | Subnets from /24 |
|------|-----------|-------|--------------|------------------|
| /25 | 128 | 128 | 126 | 2 |
| /26 | 192 | 64 | 62 | 4 |
| /27 | 224 | 32 | 30 | 8 |
| /28 | 240 | 16 | 14 | 16 |
| /29 | 248 | 8 | 6 | 32 |
| /30 | 252 | 4 | 2 | 64 |
| /31 | 254 | 2 | 2 (point-to-point) | 128 |

**The 5 steps:**
1. Find the interesting octet and its mask value.
2. Block size = 256 − mask value.
3. List the boundaries (multiples of the block size).
4. Network = floor(host value ÷ block size) × block size.
5. Broadcast = next boundary − 1. Usable hosts = the addresses between network and broadcast.

**Formulas:** Subnets = 2^(borrowed bits) · Usable hosts = 2^(host bits) − 2 · Block size = 256 − mask value

**IPv4 special ranges:**
- Private: `10/8`, `172.16/12` (to 172.31), `192.168/16`
- CGNAT: `100.64/10`
- Link-local (no DHCP reply): `169.254/16`
- Loopback: `127/8`
- Documentation: `192.0.2/24`, `198.51.100/24`, `203.0.113/24`

**IPv6:**
- 128 bits. Use /64 for each LAN subnet (SLAAC needs /64).
- Use `::` one time only. Compress the longest zero row; if equal, the first.
- No broadcast. Multicast: `ff02::1` (all nodes), `ff02::2` (all routers).
- Link-local: `fe80::/10`. ULA: `fd00::/8`. Documentation: `2001:db8::/32`.
- NDP replaces ARP. Do not block all ICMPv6.

---

## Answer Key

**§4.5**
1. `192.168.10.75/28` — Block size 16. 75 ÷ 16 = 4 → 64. Network `.64`, broadcast `.79`, hosts `.65`–`.78`.
2. `10.1.1.200/25` — Block size 128. Network `.128`, broadcast `.255`, hosts `.129`–`.254`.
3. `172.20.0.0/22` — Block size 4 in the 3rd octet. Network `172.20.0.0`, broadcast **`172.20.3.255`**, hosts `172.20.0.1`–`172.20.3.254`.
4. 50 hosts → 2⁶ − 2 = 62 ≥ 50 → 6 host bits → **/26**.
5. 14 subnets → 2⁴ = 16 ≥ 14 → borrow 4 bits → **/28**. Each subnet has 2⁴ − 2 = **14 usable hosts**.

**§6.6**
1. **`2001:db8::abc:0:0:1234`**. There are two rows of two zero groups. They have the same length, so you compress the first row (RFC 5952).
2. `fe80::1` → `fe80:0000:0000:0000:0000:0000:0000:0001`. You can see 2 groups, so `::` replaces 6 groups.
3. /56 → /64 = 8 subnet ID bits → 2⁸ = **256** /64 subnets.
4. `00:50:56` + `FF:FE` + `AB:CD:EF`. Invert the 7th bit: `00` → `02`. Interface ID = `0250:56ff:feab:cdef`. Address = **`2001:db8:1:1:250:56ff:feab:cdef`**.

**§8.1**
1. `/29` — Block size 8. Network `.32`, broadcast `.39`, hosts `.33`–`.38`.
2. `/30` — Block size 4. Network `.8`, broadcast `.11`, hosts `.9`–`.10`.
3. `/20` — Block size 16 in the 3rd octet. Network `172.16.128.0`, broadcast `172.16.143.255`, hosts `172.16.128.1`–`172.16.143.254`.
4. `/26` — Block size 64. Network `.192`, broadcast `.255`, hosts `.193`–`.254`.
5. `/23` — Block size 2 in the 3rd octet. Network `100.64.4.0`, broadcast `100.64.5.255`, hosts `100.64.4.1`–`100.64.5.254`. This address is in `100.64.0.0/10`, the shared address space for ISP carrier-grade NAT (§7.6).

**§8.2**
6. 30 hosts → 2⁵ − 2 = 30 → **/27** → **8 subnets**.
7. 60 hosts → /26 (`10.0.0.0`). 28 hosts → /27 (`10.0.0.64`). 12 hosts → /28 (`10.0.0.96`). WAN 1 → /30 (`10.0.0.112`). WAN 2 → /30 (`10.0.0.116`).
8. Four adjacent /24 networks. The first network value (4) is a multiple of the number of networks (4), so the fast method works. /24 − 2 = **`10.1.4.0/22`**.
9. The host is in `192.168.1.128/25` (hosts `.129`–`.254`). The gateway `192.168.1.1` is in the different subnet `192.168.1.0/25`. A gateway must be in the subnet of the host, thus the host cannot use this gateway. Correct the mask to /24, or use a gateway address in `.129`–`.254`.

---

*Do the drills again one week later, without notes. If you get the correct answers, you know the topic.*
