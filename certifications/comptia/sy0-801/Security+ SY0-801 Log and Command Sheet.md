# Security+ SY0-801: Log and Command Sheet

25 Dec 2026 · @Den

## How to read any log line

One line rarely proves an attack; the pattern does. Ask the same five questions every time:

1. **When?** Is the time normal for this user or system? Check the time zone before you compare two logs.
2. **From where?** An inside address (such as 10.x.x.x) or an outside one?
3. **What was tried?** A login, a connection, a web request?
4. **Did it work?** Look for failed or accepted, DENY or ALLOW, 404 or 200.
5. **How often?** Once, or hundreds of times? One account, or many?

All lines here are invented for practice. Company servers use 192.0.2.x, the internal network is 10.0.x.x, and outside addresses are 203.0.113.x and 198.51.100.x. The nmap examples use a practice network, 192.168.56.x. Some long lines are shortened. Objectives covered: 1.3, 2.5, 4.1, 4.3, 4.4 and 4.8.

## Login logs

`sshd` is the Secure Shell (SSH) service, used for remote login.

**One account, many passwords, then success**

```
Dec 25 02:14:01 web01 sshd[2211]: Failed password for root from 203.0.113.50 port 51514 ssh2
Dec 25 02:14:03 web01 sshd[2211]: Failed password for root from 203.0.113.50 port 51514 ssh2
(212 more failures)
Dec 25 02:21:40 web01 sshd[2390]: Accepted password for root from 203.0.113.50 port 51990 ssh2
```

This is a **brute force attack that worked**. The key line is the last one: Accepted, from the same address. Next step: contain the server, then change the password.

**Many accounts, one try each**

```
Dec 25 03:00:01 web01 sshd[3101]: Failed password for anna from 203.0.113.50 port 40110 ssh2
Dec 25 03:00:04 web01 sshd[3102]: Failed password for piotr from 203.0.113.50 port 40112 ssh2
Dec 25 03:00:07 web01 sshd[3103]: Failed password for marek from 203.0.113.50 port 40114 ssh2
```

This is most likely **password spraying**: one common password against many accounts, with so few tries on each account that none is locked. The log does not show the password, so leaked username and password pairs (**credential stuffing**) can look the same.

**Accounts that do not exist**

```
Dec 25 03:05:11 web01 sshd[3120]: Failed password for invalid user oracle from 203.0.113.50 port 40210 ssh2
Dec 25 03:05:13 web01 sshd[3121]: Failed password for invalid user test from 203.0.113.50 port 40212 ssh2
```

The attacker is **guessing usernames (user enumeration)**. The words “invalid user” usually mean that the account does not exist. They can also mean that the account may not use SSH.

**A normal user using administrator rights**

```
Dec 25 03:22:09 web01 sudo:    anna : TTY=pts/0 ; PWD=/home/anna ; USER=root ; COMMAND=/usr/bin/cat /etc/shadow
```

Anna used `sudo` to read the file that holds the password hashes. The command was allowed, but it is **suspicious**: check whether it was really Anna. PWD is the current folder, not a password. USER is the account that the command runs as.

**One user, two distant places**

```
2026-12-25T08:01:12Z  user=marek  result=success  city=Warsaw  mfa=passed
2026-12-25T08:11:40Z  user=marek  result=success  city=Tokyo   mfa=not_required
```

This is **impossible travel**. The second login also skipped multifactor authentication (MFA), which can mean a stolen session. A virtual private network (VPN) can cause a false alarm, so check that first.

**Windows event numbers**

The objectives do not name these, so treat them as extra.

| Event ID | Meaning | Suspicious when |
| --- | --- | --- |
| 4624 | Successful login | It follows many 4625 events |
| 4625 | Failed login | There are many in a short time |
| 4740 | Account locked out | Many accounts lock at once |
| 4720 | Account created | Nobody asked for it |
| 4732 | User added to a local security group | The group is Administrators |
| 1102 | Security log cleared | Almost always: someone may be hiding tracks |

## Firewall logs

Read them as: action, protocol, source address and port, then destination address and port. **The destination port tells you which service was the target.**

**One source, many ports**

```
03:10:01 DENY  TCP 203.0.113.50:40112 -> 192.0.2.10:21
03:10:01 DENY  TCP 203.0.113.50:40113 -> 192.0.2.10:22
03:10:01 DENY  TCP 203.0.113.50:40114 -> 192.0.2.10:23
03:10:02 ALLOW TCP 203.0.113.50:40115 -> 192.0.2.10:443
```

This is a **port scan** (active reconnaissance). The firewall let the attacker reach port 443, so that port is probably open. ALLOW alone does not prove that a service answered.

**Many sources, one target**

```
14:00:01 ALLOW TCP 203.0.113.7:52001  -> 192.0.2.10:443 SYN
14:00:01 ALLOW TCP 198.51.100.8:41877 -> 192.0.2.10:443 SYN
14:00:01 ALLOW TCP 203.0.113.91:60412 -> 192.0.2.10:443 SYN
(48,000 more in one minute, no connection completed)
```

This is a **distributed denial of service (DDoS)**, here a SYN flood. SYN is the first packet of a Transmission Control Protocol (TCP) connection. The connections are started but never finished.

**Large upload at night**

```
02:05:44 ALLOW TCP 10.0.5.23:50122 -> 198.51.100.77:443 bytes_out=4800000000 bytes_in=120000
```

Possible **data exfiltration**: 4.8 GB went out from one computer at 2 a.m. Compare the direction: bytes\_out is far larger than bytes\_in.

**The same small connection every minute**

```
09:00:00 ALLOW TCP 10.0.5.31:49810 -> 198.51.100.99:443 bytes_out=312
09:01:00 ALLOW TCP 10.0.5.31:49822 -> 198.51.100.99:443 bytes_out=312
09:02:00 ALLOW TCP 10.0.5.31:49835 -> 198.51.100.99:443 bytes_out=312
```

This looks like **beaconing**: malware checking in with its command and control server. People are not this regular. Some normal software is, so check the address.

**A real Linux firewall line**

```
[UFW BLOCK] IN=eth0 OUT= SRC=203.0.113.50 DST=192.0.2.10 LEN=60 PROTO=TCP SPT=40112 DPT=23 SYN
```

A **Telnet connection was blocked**. `SRC` is the source, `DST` the destination, `SPT` the source port, and `DPT` the destination port, here 23.

### Firewall rules

Most firewalls read rules from the top and stop at the first match.

| No. | Action | Source | Destination | Port |
| --- | --- | --- | --- | --- |
| 1 | ALLOW | Any | 192.0.2.10 (web server) | TCP 443 |
| 2 | ALLOW | 10.0.9.0/24 (administrators) | 192.0.2.10 | TCP 22 |
| 3 | DENY | Any | Any | Any |

Everyone can open the website, only administrators can use Secure Shell (SSH), and everything else is blocked. If rule 3 were first, nothing would work. If an ALLOW covers the same traffic as a DENY below it, that DENY never works.

## Web server logs

Web servers use Hypertext Transfer Protocol (HTTP). A normal line looks like this:

```
203.0.113.50 - - [25/Dec/2026:03:20:11 +0100] "GET /index.html HTTP/1.1" 200 5120 "-" "Mozilla/5.0"
```

In order: client address, two user fields (usually empty), time, request, **status code**, size of the answer in bytes, previous page, and browser.

| Status | Meaning | Security clue |
| --- | --- | --- |
| 200 | OK | The request worked. After an attack string, be worried |
| 302 | Redirect | Often follows a successful login |
| 401 | Not authenticated | Many in a row: password guessing |
| 403 | Forbidden | Someone tried something they may not do |
| 404 | Not found | Many in a row: searching for hidden pages |
| 500 | Server error | After odd input: the attack may have broken something |

Attack strings are often encoded. Learn these: `%20` is a space, `%27` is `'`, `%3C` is `<`, `%3E` is `>`, `%2F` is `/`, and `%3B` is `;`.

**Structured Query Language (SQL) injection**

```
"GET /products?id=1%27%20OR%201=1-- HTTP/1.1" 200 84211
```

Decoded: `1' OR 1=1--`. A status of 200 and a much larger answer than usual suggest that it worked.

**Cross-site scripting (XSS)**

```
"GET /search?q=%3Cscript%3Ealert(1)%3C/script%3E HTTP/1.1" 200 2210
```

Decoded: `<script>alert(1)</script>`. The status shows only that the page loaded, not that the script ran.

**Directory traversal**

```
"GET /download?file=../../../../etc/passwd HTTP/1.1" 200 1843
```

The `../` steps climb out of the web folder. A status of 200 with 1,843 bytes suggests that the file was sent.

**Command injection**

```
"GET /ping?host=8.8.8.8;cat%20/etc/passwd HTTP/1.1" 200 1990
```

The `;` ends the expected command and starts a second one. A status of 200 does not prove that the second command ran: compare the size of the answer with a normal one.

**Server-side request forgery (SSRF)**

```
"GET /fetch?url=http://169.254.169.254/latest/meta-data/ HTTP/1.1" 200 640
```

The server is asked to open an internal address. `169.254.169.254` is where cloud servers keep their own settings, sometimes with access keys. A status of 200 suggests that it worked, but does not prove it.

**Searching for hidden pages**

```
"GET /admin HTTP/1.1" 404 196
"GET /backup.zip HTTP/1.1" 404 196
"GET /.git/config HTTP/1.1" 200 412
```

This is **forced browsing**. The last line is the problem: a code repository is public.

**Password guessing on a web form**

```
"POST /login HTTP/1.1" 401 310
(180 more with 401)
"POST /login HTTP/1.1" 302 0
```

A **brute force or spraying attack that probably worked**: 401 changes to 302.

## Commands

Scan or capture only on systems you own or have written permission to test.

### nmap: what is on the network?

| Command | What it does |
| --- | --- |
| `nmap -sn 192.168.56.0/24` | Finds live hosts, without scanning ports |
| `nmap -sS 192.168.56.101` | SYN scan: does not finish the connection. Needs administrator rights |
| `nmap -sT 192.168.56.101` | Full connection scan: easier for the target to log |
| `nmap -sU 192.168.56.101` | Scans User Datagram Protocol (UDP) ports; slow. Needs administrator rights |
| `nmap -sV 192.168.56.101` | Finds the version of each service |
| `nmap -O 192.168.56.101` | Guesses the operating system. Needs administrator rights |
| `nmap -p- 192.168.56.101` | All 65,535 ports, not only the 1,000 most common |

```
PORT     STATE    SERVICE VERSION
21/tcp   open     ftp     vsftpd 2.3.4
23/tcp   open     telnet  Linux telnetd
3306/tcp filtered mysql
```

**Open** means a service answers. **Closed** means the host answers, but no service is there. **Filtered** means that something, usually a firewall, blocks the probe. In this result, Telnet sends passwords unencrypted, and vsftpd 2.3.4 is a version known for a backdoor.

### tcpdump: what is being sent?

| Command | What it does |
| --- | --- |
| `tcpdump -i eth0 -n` | Shows traffic on one interface, without looking up names |
| `tcpdump -i eth0 -w capture.pcap` | Saves packets to a file, for example for Wireshark |
| `tcpdump -r capture.pcap` | Reads a saved file |
| `tcpdump -i eth0 host 10.0.5.23 and port 80` | Shows only this host and this port |
| `tcpdump -i eth0 -A port 21` | Shows the content as text |

**A half-open scan of an open port**

```
IP 203.0.113.50.40112 > 192.0.2.10.22: Flags [S], length 0
IP 192.0.2.10.22 > 203.0.113.50.40112: Flags [S.], length 0
IP 203.0.113.50.40112 > 192.0.2.10.22: Flags [R], length 0
```

The last number of each address is the port. `[S]` is SYN, `[S.]` is SYN-ACK, and `[R]` is reset. The server answered, so the port is open, but the scanner stopped before connecting. A normal connection has `[.]` (ACK, acknowledgement) as its third line. A closed port answers `[R.]`.

**Passwords in clear text**

```
IP 10.0.5.23.50110 > 10.0.5.40.21: Flags [P.], length 11: FTP: USER anna
IP 10.0.5.23.50110 > 10.0.5.40.21: Flags [P.], length 17: FTP: PASS Winter2026
```

File Transfer Protocol (FTP) has no encryption. Replace it with SSH File Transfer Protocol (SFTP).

### dig: what does the Domain Name System (DNS) say?

| Command | What it does |
| --- | --- |
| `dig example.com` | Finds the address (A record) |
| `dig MX example.com` | Finds the mail servers |
| `dig +short TXT example.com` | Shows text records, including the email rules below |
| `dig @192.0.2.53 example.com` | Asks one specific DNS server |
| `dig -x 192.0.2.10` | Finds the name for an address |
| `dig AXFR example.com @ns1.example.com` | Asks for a copy of all records. Strangers should be refused |

```
$ dig +short TXT example.com
"v=spf1 ip4:192.0.2.25 -all"
$ dig +short TXT _dmarc.example.com
"v=DMARC1; p=reject; rua=mailto:reports@example.com"
```

The first is the Sender Policy Framework (SPF) record: only 192.0.2.25 may send mail for this domain. The second is the Domain-based Message Authentication, Reporting, and Conformance (DMARC) record. Its policy can be `none` (only report), `quarantine` (treat as suspicious) or `reject`.

DomainKeys Identified Mail (DKIM) is the third email record. It holds the public key that checks the signature on a message.

If two DNS servers give different addresses for the same name, it may be **DNS poisoning**. Large websites also do this normally, so check who owns the address.

### openssl: hashes, keys and certificates

| Command | What it does |
| --- | --- |
| `openssl dgst -sha256 file.txt` | Makes a hash, to check integrity |
| `openssl enc -aes-256-cbc -pbkdf2 -in file.txt -out file.enc` | Encrypts a file with a password (symmetric) |
| `openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out private.pem` | Makes a private key |
| `openssl pkey -in private.pem -pubout -out public.pem` | Takes the public key from it |
| `openssl dgst -sha256 -sign private.pem -out file.sig file.txt` | Signs with the **private** key |
| `openssl dgst -sha256 -verify public.pem -signature file.sig file.txt` | Checks the signature with the **public** key |
| `openssl req -new -key private.pem -out request.csr` | Makes a certificate signing request (CSR) |
| `openssl x509 -in cert.pem -noout -subject -issuer -dates` | Shows who a certificate is for, who signed it and when it expires |
| `openssl s_client -connect example.com:443 -servername example.com` | Connects to a site and shows its certificate |

```
subject=CN = shop.example.com
issuer=CN = shop.example.com
Verify return code: 18 (self-signed certificate)
```

The subject and the issuer are the same, so the certificate is **self-signed** and browsers will not trust it. Code `0 (ok)` means that this computer trusts the certificate and its dates are valid, but not that the name matches the site, and `10 (certificate has expired)` means that it is out of date.

## Test yourself

Say what each one shows before you look at the answers.

```
1.  "GET /view?page=..%2F..%2Fetc%2Fpasswd HTTP/1.1" 403 199
2.  Failed password for anna, piotr, marek, ola, jan: one try each, same source address
3.  DENY TCP 203.0.113.9 -> 192.0.2.10 ports 1 to 1024, within 5 seconds
4.  "GET /item?id=5%27%20UNION%20SELECT%20password%20FROM%20users-- HTTP/1.1" 500 88
5.  Verify return code: 10 (certificate has expired)
6.  "v=DMARC1; p=none; rua=mailto:reports@example.com"
7.  ALLOW TCP 10.0.5.31 -> 198.51.100.99:443, 312 bytes, every 60 seconds
8.  Event 1102 at 03:40, after a successful administrator login at 03:31
```

**Answers**

1. Directory traversal. Status 403: it was blocked.
2. Password spraying is most likely. No success is shown.
3. A port scan. Every attempt was denied.
4. SQL injection. Status 500: the input reached the database or broke the page, so the application needs fixing.
5. The certificate is out of date. Renew it.
6. DMARC only reports. Fake mail is not rejected yet.
7. Beaconing to a possible command and control server. Isolate the computer and investigate.
8. The security log was cleared, possibly to hide tracks. Look at copies of the logs on the central log server.
