# Security+ SY0-801: Which One Do I Choose?

25 Dec 2026 · @Den

## How to use it

Start at the top of a path and stop at the first “yes”. Find the words in the question that answer each step; do not add facts that the question does not give.

The order is a study aid, not an official rule. Real systems often combine several of these.

Names follow the CompTIA exam objectives, version 2.0. Where the objectives use an unusual word, the common word is given too.

Study only the paths of your current week:

| Week | Paths |
| --- | --- |
| 1 | [Security controls](#mk0k9xxjbkb.6817) |
| 4 | [Architecture models](#mk0k9xxjbkb.7749) · [Protecting data](#mk0k9xxjbkb.2232) · [Recovery sites](#mk0k9xxjbkb.1245) · [Availability and recovery tests](#mk0k9xxjbkb.8831) |
| 5 | [Security tools](#mk0k9xxjbkb.9932) · [Access control models](#mk0k9xxjbkb.320) · [Login and identity](#mk0k9xxjbkb.11415) |
| 6 | [Incident response](#mk0k9xxjbkb.12567) |
| 7 | [Company documents](#mk0k9xxjbkb.14894) · [Risk treatment](#mk0k9xxjbkb.15700) · [Agreement types](#mk0k9xxjbkb.3516) · [Checks and tests](#mk0k9xxjbkb.13589) |

Weeks 2 and 3 are about recognising attacks, so use the [trigger sheet](Security+%20SY0-801%20Scenario%20Trigger%20Sheet.md) for them.

## Access control models

*Diagram: Access control: who or what decides? (access control models · 7 steps)*

+ Do security clearance and labels decide?
+ Mandatory access · control (MAC)
+ Does the owner of the file or folder decide?
+ Discretionary access · control (DAC)
+ Are rights given only when needed, then removed?
+ Just-in-time access
+ Is time the main limit, such as work hours or weekdays?
+ Time-based access
+ Are several facts combined, such as user, device and place?
+ Attribute-based · control (ABAC)
+ Does the job or department decide?
+ Role-based access · control (RBAC)
+ Do the same fixed conditions apply to everyone?
+ Rule-based access
+ Do security clearance and labels decide? → Mandatory access: yes
+ Do security clearance and labels decide? → Does the owner of the file or folder decide?: no
+ Does the owner of the file or folder decide? → Discretionary access
+ Does the owner of the file or folder decide? → Are rights given only when needed, then removed?
+ Are rights given only when needed, then removed? → Just-in-time access
+ Are rights given only when needed, then removed? → Is time the main limit, such as work hours or weekdays?
+ Is time the main limit, such as work hours or weekdays? → Time-based access
+ Is time the main limit, such as work hours or weekdays? → Are several facts combined, such as user, device and place?
+ Are several facts combined, such as user, device and place? → Attribute-based
+ Are several facts combined, such as user, device and place? → Does the job or department decide?
+ Does the job or department decide? → Role-based access
+ Does the job or department decide? → Do the same fixed conditions apply to everyone?
+ Do the same fixed conditions apply to everyone? → Rule-based access

Attribute-based access control (ABAC) is an extra: the exam objectives do not name it, but it can appear as a wrong answer. If it is not among the answers, skip that step.

The objectives write the models as words: mandatory, discretionary, role-based, rule-based, time-based and just-in-time. The short names MAC, DAC and RBAC come from books.

**Traps**

- **Role or rule?** Both shorten to RBAC in some books. A role belongs to a person’s job. A rule applies to everyone, like a firewall rule.
- **Just-in-time or time-based?** Just-in-time is given when it is needed and removed soon after, when the task or a short time limit ends. Time-based follows a clock or calendar, such as weekdays from 9 to 17 or fixed dates.
- **MAC or DAC?** In MAC, even the person who made the file cannot change who may read it.

**Practice**

1. Nurses can open patient records. Receptionists can open only the calendar.
2. A document is marked Secret. Staff without that clearance cannot open it, even if its author agrees.
3. An engineer gets administrator rights for one repair and loses them when the ticket closes.
4. Ola shares her own folder with two colleagues.
5. Warehouse staff can log in only during their shift.

**Answers:** 1 role-based, 2 mandatory, 3 just-in-time, 4 discretionary, 5 time-based.

## Recovery sites

*Diagram: Recovery site: how long can you wait? (recovery sites · 3 steps)*

+ Is all ready, with current data, or only an hour or two allowed?
+ Hot site
+ Some equipment there, or a wait · of hours or days (not empty)?
+ Warm site
+ Is a week or more fine, or are there only power and space?
+ Cold site
+ Is all ready, with current data, or only an hour or two allowed? → Hot site: yes
+ Is all ready, with current data, or only an hour or two allowed? → Some equipment there, or a wait: no
+ Some equipment there, or a wait → Warm site
+ Some equipment there, or a wait → Is a week or more fine, or are there only power and space?
+ Is a week or more fine, or are there only power and space? → Cold site

The times are typical, not official limits. If the question says what is already at the site, trust that more than the time. An empty site is cold, even if equipment can arrive in a few days:

| Site | Power and space | Equipment | Current data | Cost |
| --- | --- | --- | --- | --- |
| Hot | Yes | Yes, running | Yes, or almost | Highest |
| Warm | Yes | Yes, or some of it | No, restore it first | Medium |
| Cold | Yes | No | No | Lowest |

**Traps**

- The recovery time objective (RTO) is the longest acceptable downtime. It chooses the **site**.
- The recovery point objective (RPO) is the most data you can lose, measured in time. It mainly chooses **how often you copy the data**. An RPO near zero needs constant copying, as at a hot site.
- A second site in the same city does not help if one flood hits both.

**Practice**

1. A payment company loses money every minute that it is offline.
2. A small archive can stay closed for a month and has little money.
3. Servers are installed at the second site, but last night’s backup must be loaded first.
4. The company can lose at most 15 minutes of data. Does this choose the site?

**Answers:** 1 hot, 2 cold, 3 warm, 4 no: this is the RPO, so copy the data at least every 15 minutes.

## Protecting data

*Diagram: Protecting data: what do you need? (data protection methods · 7 steps)*

+ Prove who sent it, and that it was not changed?
+ Digital signature
+ Store passwords so that they cannot be read back?
+ Hashing with salt
+ Only check that a file was not changed?
+ Hashing
+ Hide part of a value, or make safe test data from real data?
+ Masking
+ Use a substitute value, with the original in a secure vault?
+ Tokenization
+ Study the data without knowing who the people are?
+ Deidentification
+ Keep it secret, but readable again with a key?
+ Encryption
+ Prove who sent it, and that it was not changed? → Digital signature: yes
+ Prove who sent it, and that it was not changed? → Store passwords so that they cannot be read back?: no
+ Store passwords so that they cannot be read back? → Hashing with salt
+ Store passwords so that they cannot be read back? → Only check that a file was not changed?
+ Only check that a file was not changed? → Hashing
+ Only check that a file was not changed? → Hide part of a value, or make safe test data from real data?
+ Hide part of a value, or make safe test data from real data? → Masking
+ Hide part of a value, or make safe test data from real data? → Use a substitute value, with the original in a secure vault?
+ Use a substitute value, with the original in a secure vault? → Tokenization
+ Use a substitute value, with the original in a secure vault? → Study the data without knowing who the people are?
+ Study the data without knowing who the people are? → Deidentification
+ Study the data without knowing who the people are? → Keep it secret, but readable again with a key?
+ Keep it secret, but readable again with a key? → Encryption

Deidentification removes names and other details that show who a person is. The objectives also name obfuscation (make data or code hard to understand), filtering (block or remove certain data) and data transpose (change the order or position of data).

If the answer is encryption, choose the kind:

| The question says | Choose |
| --- | --- |
| A lost or stolen laptop | Full disk encryption |
| A large amount of data, fast | Symmetric encryption, such as Advanced Encryption Standard (AES) |
| Two sides that share no key yet | Asymmetric encryption or key exchange |
| Data moving between a browser and a website | Transport Layer Security (TLS) |
| Only some records in a database | Record encryption |
| Only some files | File encryption |
| One partition of a disk | Partition encryption |
| One logical drive, which can cover several disks | Volume encryption |
| A whole database | Database encryption |

If the question asks **who**, choose the role:

| The question says | Choose |
| --- | --- |
| Is responsible for the data and decides its classification | Data owner |
| Does the daily technical work, such as backups | Data custodian |
| Keeps the data correct and checks that the rules for it are followed | Data steward |
| Decides why and how personal data is used | Data controller |
| Uses personal data only as the controller orders | Data processor |
| Is hired by the processor to do part of that work | Data subprocessor |

**Traps**

- **Hashing is not encryption.** A hash has no key and cannot be turned back.
- **Tokenization or encryption?** A token is looked up in a vault. Encrypted data is opened with a key.
- **Masking or tokenization?** Masking hides or changes characters, on a screen or in a copy for testing. Tokenization replaces the stored value with a token, and the original stays in a vault.
- **Encoding, such as Base64, protects nothing.** Anyone can reverse it.

**Practice**

1. A shop wants to charge returning customers. It stores only a substitute value, and the payment company keeps the real card number.
2. The help desk must see only the last four digits of an account number.
3. You download a program and compare a value with the one on the publisher’s site.
4. Contracts must show who signed them, and that nobody changed them later.
5. Backup tapes travel by courier, and the content must stay secret.

**Answers:** 1 tokenization, 2 masking, 3 hashing, 4 digital signature, 5 encryption.

## Agreement types

*Diagram: Agreements: what is the document for? (agreement types · 6 steps)*

+ Is the main aim to keep information secret?
+ Non-disclosure · agreement (NDA)
+ Does a contract promise a measured level of service?
+ Service-level · agreement (SLA)
+ Vendor tasks, results and dates for one project?
+ Statement of work · (SOW)
+ Does it set general terms for all later work with a vendor?
+ Master services · agreement (MSA)
+ Does each partner accept its own specific, binding duties?
+ Memorandum of · agreement (MOA)
+ Is it only a shared aim, often not legally binding?
+ Memorandum of · understanding (MOU)
+ Is the main aim to keep information secret? → Non-disclosure: yes
+ Is the main aim to keep information secret? → Does a contract promise a measured level of service?: no
+ Does a contract promise a measured level of service? → Service-level
+ Does a contract promise a measured level of service? → Vendor tasks, results and dates for one project?
+ Vendor tasks, results and dates for one project? → Statement of work
+ Vendor tasks, results and dates for one project? → Does it set general terms for all later work with a vendor?
+ Does it set general terms for all later work with a vendor? → Master services
+ Does it set general terms for all later work with a vendor? → Does each partner accept its own specific, binding duties?
+ Does each partner accept its own specific, binding duties? → Memorandum of · agreement (MOA)
+ Does each partner accept its own specific, binding duties? → Is it only a shared aim, often not legally binding?
+ Is it only a shared aim, often not legally binding? → Memorandum of · understanding (MOU)

The objectives also name these. Check this table first if the question is about limits for a penetration test, a target on its own, or choosing a vendor. The objectives list the service-level objective with the agreement types:

| Document | Use it when |
| --- | --- |
| Service-level objective (SLO) | You need the target itself, such as 99.9% uptime. The SLA is the contract around it |
| Rules of engagement | You set what a penetration tester may do, where and when |
| Request for information (RFI) | You are still learning what vendors can offer |
| Request for proposal (RFP) | You know the problem and want vendors to suggest a solution |
| Request for quote (RFQ) | You know exactly what you want and need a price |
| Expression of interest (EOI) | A vendor says that it wants to take part, before it sends a full proposal |

**Traps**

- **MSA or SOW?** The MSA comes once. Each new project gets its own SOW under it.
- **MOU or MOA?** An MOU states an intention and usually does not bind. An MOA has specific duties.
- **SLA or SOW?** An SLA says how well a service must run. An SOW says what will be delivered.

**Practice**

1. The provider pays you back if the website is down for more than 45 minutes a month.
2. Two universities write that they would like to share research one day.
3. A consultant will deliver a security report by 30 June for a fixed price.
4. Before a demonstration, the vendor must promise not to talk about your systems.
5. Two agencies agree that one supplies the staff and the other supplies the building.
6. You sign general terms now and will order separate projects over three years.

**Answers:** 1 SLA, 2 MOU, 3 SOW, 4 NDA, 5 MOA, 6 MSA.

## Security controls

*Diagram: Control type: what does it do? (control types · 6 steps)*

+ Is it a substitute, because the best control is not possible?
+ Compensating
+ Does it tell people what to do, such as a written policy?
+ Directive
+ Does it block the event before it happens?
+ Preventive
+ Does it only discourage people, such as a warning sign?
+ Deterring
+ Does it only notice or record the event?
+ Detective
+ Does it limit or repair the damage afterwards?
+ Corrective
+ Is it a substitute, because the best control is not possible? → Compensating: yes
+ Is it a substitute, because the best control is not possible? → Does it tell people what to do, such as a written policy?: no
+ Does it tell people what to do, such as a written policy? → Directive
+ Does it tell people what to do, such as a written policy? → Does it block the event before it happens?
+ Does it block the event before it happens? → Preventive
+ Does it block the event before it happens? → Does it only discourage people, such as a warning sign?
+ Does it only discourage people, such as a warning sign? → Deterring
+ Does it only discourage people, such as a warning sign? → Does it only notice or record the event?
+ Does it only notice or record the event? → Detective
+ Does it only notice or record the event? → Does it limit or repair the damage afterwards?
+ Does it limit or repair the damage afterwards? → Corrective

The type says what a control does. The category says what kind of thing it is:

| Category | Examples |
| --- | --- |
| Technical/logical | Firewall, encryption, antivirus |
| Managerial/administrative | Risk assessment, written policy |
| Operational | Staff training, guard patrols |
| Physical/environmental | Fence, lock, camera |

**Traps**

- **Read whether the question wants a type or a category.** A lock is preventive by type and physical by category.
- **One control can have several types.** A camera that people can see deters. A camera recording that you check later detects. Follow the purpose in the question.

* **Directive or deterring?** A policy or instruction directs. A sign that is there to scare people away deters. The objectives say “deterring”; many books say “deterrent”.

**Practice**

1. A turnstile stops anyone without a badge.
2. Files are restored from a backup after an attack.
3. An old machine cannot be patched, so it is moved to its own network segment.
4. A sign says that trespassers will be reported to the police.
5. An alarm sounds when a door is forced open.

**Answers:** 1 preventive, 2 corrective, 3 compensating, 4 deterring, 5 detective.

## Architecture models

*Diagram: Architecture: what does it need? (architecture models · 8 steps)*

+ No connection to any other network at all?
+ Air-gapped network
+ Do organisations with the same needs share one cloud?
+ Community cloud
+ Is a private system joined to a public cloud?
+ Hybrid cloud
+ Are two or more cloud providers used?
+ Multicloud
+ Must everything run on your own hardware, with no cloud?
+ On-premises
+ Run code with no servers for you to manage?
+ Serverless
+ Split one application into small, separate services?
+ Microservices
+ Build the same environment again and again from files?
+ Infrastructure as · code (IaC)
+ No connection to any other network at all? → Air-gapped network: yes
+ No connection to any other network at all? → Build the same environment again and again from files?: no
+ Do organisations with the same needs share one cloud? → Community cloud
+ Do organisations with the same needs share one cloud? → Is a private system joined to a public cloud?
+ Is a private system joined to a public cloud? → Hybrid cloud
+ Is a private system joined to a public cloud? → Are two or more cloud providers used?
+ Are two or more cloud providers used? → Multicloud
+ Are two or more cloud providers used? → Must everything run on your own hardware, with no cloud?
+ Must everything run on your own hardware, with no cloud? → On-premises
+ Must everything run on your own hardware, with no cloud? → Run code with no servers for you to manage?
+ Run code with no servers for you to manage? → Serverless
+ Run code with no servers for you to manage? → Split one application into small, separate services?
+ Split one application into small, separate services? → Microservices
+ Build the same environment again and again from files? → Infrastructure as
+ Build the same environment again and again from files? → Do organisations with the same needs share one cloud?

If none of these fits, choose between a public cloud (shared by many customers, low starting cost) and a private cloud (used by one organisation, more control). A private cloud can also stand in the company’s own data centre.

Systems that control machines, such as in a factory or power plant, are operational technology (OT). They are often old and hard to patch, so separate them from the office network.

**Traps**

- **Hybrid or multicloud?** Hybrid joins private and public. Multicloud means several providers.
- **Air gap or segmentation?** An air gap has no connection. Logical segmentation, such as a virtual local area network (VLAN), only separates traffic on shared equipment.
- **Who is responsible?** The provider protects the cloud itself. The customer protects its data, accounts and settings. On a rented virtual machine, the customer also patches the operating system.

**Practice**

1. A company keeps payroll in its own data centre and runs its website in a public cloud. The two are connected.
2. A control system in a power plant must have no network connection to anything else.
3. Five hospitals with the same legal rules pay for one shared cloud.
4. Developers want to upload code that runs when a file arrives, and never manage a server.
5. A team wants every test environment to be identical and rebuilt from versioned files.

**Answers:** 1 hybrid, 2 air-gapped, 3 community, 4 serverless, 5 IaC.

## Availability and recovery tests

If the question asks for a kind of test or exercise, skip the path and use the first table below it.

*Diagram: Availability: what must you survive? (availability methods · 7 steps)*

+ Must capacity grow and shrink with demand?
+ Autoscaling
+ Must requests be spread across several servers?
+ Load balancing
+ Must servers act as one and take over for each other?
+ Clustering
+ Could one vendor's flaw stop everything at once?
+ Platform diversity
+ Is power lost for minutes, or until the generator starts?
+ Uninterruptible · power supply (UPS)
+ Is power lost for hours or days?
+ Power generator
+ Is data deleted, damaged or locked by ransomware?
+ Backup
+ Must capacity grow and shrink with demand? → Autoscaling: yes
+ Must capacity grow and shrink with demand? → Must requests be spread across several servers?: no
+ Must requests be spread across several servers? → Load balancing
+ Must requests be spread across several servers? → Must servers act as one and take over for each other?
+ Must servers act as one and take over for each other? → Clustering
+ Must servers act as one and take over for each other? → Could one vendor's flaw stop everything at once?
+ Could one vendor's flaw stop everything at once? → Platform diversity
+ Could one vendor's flaw stop everything at once? → Is power lost for minutes, or until the generator starts?
+ Is power lost for minutes, or until the generator starts? → Uninterruptible
+ Is power lost for minutes, or until the generator starts? → Is power lost for hours or days?
+ Is power lost for hours or days? → Power generator
+ Is power lost for hours or days? → Is data deleted, damaged or locked by ransomware?
+ Is data deleted, damaged or locked by ransomware? → Backup

To choose a test, ask how much of the real system it touches:

| Test | What happens |
| --- | --- |
| Tabletop exercise | People only talk through the plan |
| Simulation | People act out their steps in a realistic but safe setting |
| Parallel processing | The recovery system runs beside the live one, which stays in use |
| Failover | Work really moves to the standby system |
| Restoration testing | A backup is really restored, to prove that it works |

Power and repair measures:

| The question says | Choose |
| --- | --- |
| One power supply inside a server fails | Redundant power supply (RPS) |
| A sudden high voltage could damage equipment | Surge protector |
| Average time to repair | Mean time to repair (MTTR) |
| Average time between failures | Mean time between failures (MTBF) |

**Traps**

- **Against ransomware, an ordinary connected backup is not enough.** Choose an immutable backup (nobody can change it; the objectives say “immutability”) or an offline one.
- **A successful backup job proves nothing about recovery.** Only restoration testing does.

**Practice**

1. A shop needs more servers on sale days and fewer on normal days.
2. The servers must stay on for the 30 seconds before the generator starts.
3. Managers discuss a fire scenario around a table.
4. All firewalls come from one vendor, and one bug could disable them all.
5. Production really moves to the second site for one hour.

**Answers:** 1 autoscaling, 2 UPS, 3 tabletop exercise, 4 platform diversity, 5 failover.

## Security tools

First check two special cases. **Several protections in one device:** unified threat management (UTM). **Automatic response steps that connect many separate tools:** security orchestration, automation, and response (SOAR), which the objectives list as the tool “orchestration”. Otherwise, use the path.

The short names in the drawing are: security information and event management (SIEM), extended detection and response (XDR), endpoint detection and response (EDR), intrusion prevention system (IPS), intrusion detection system (IDS) and Structured Query Language (SQL).

*Diagram: Security tool: what must it do? (security tools · 10 steps)*

+ Stop attacks on a web app, such as SQL injection?
+ Web application · firewall (WAF)
+ Stop sensitive data from leaving the company?
+ Data loss prevention · (DLP)
+ Check a device before it joins the network?
+ Network access · control (NAC)
+ Set up, control or erase phones and tablets?
+ Mobile device · management (MDM)
+ Collect and compare logs from many systems?
+ SIEM
+ Stop threats on endpoints, and also in network and cloud?
+ XDR
+ Detect and stop threats only on computers and servers?
+ EDR
+ Attract attackers to one fake system?
+ Honeypot
+ Block attacks in network traffic as they pass?
+ IPS
+ Only alert about attacks in network traffic?
+ IDS
+ Stop attacks on a web app, such as SQL injection? → Web application: yes
+ Stop attacks on a web app, such as SQL injection? → Stop sensitive data from leaving the company?: no
+ Stop sensitive data from leaving the company? → Data loss prevention
+ Stop sensitive data from leaving the company? → Check a device before it joins the network?
+ Check a device before it joins the network? → Network access
+ Check a device before it joins the network? → Set up, control or erase phones and tablets?
+ Set up, control or erase phones and tablets? → Mobile device
+ Set up, control or erase phones and tablets? → Collect and compare logs from many systems?
+ Collect and compare logs from many systems? → SIEM
+ Collect and compare logs from many systems? → Stop threats on endpoints, and also in network and cloud?
+ Stop threats on endpoints, and also in network and cloud? → XDR
+ Stop threats on endpoints, and also in network and cloud? → Detect and stop threats only on computers and servers?
+ Detect and stop threats only on computers and servers? → EDR
+ Detect and stop threats only on computers and servers? → Attract attackers to one fake system?
+ Attract attackers to one fake system? → Honeypot
+ Attract attackers to one fake system? → Block attacks in network traffic as they pass?
+ Block attacks in network traffic as they pass? → IPS
+ Block attacks in network traffic as they pass? → Only alert about attacks in network traffic?
+ Only alert about attacks in network traffic? → IDS

These also appear as answers:

| The question says | Choose |
| --- | --- |
| Allow or block by address and port | Layer 4 firewall |
| Allow or block by the content of the traffic | Layer 7 firewall |
| Block categories of websites | Content filter |
| Open a suspicious file safely | Sandboxing |

Decoys and programs:

| The question says | Choose |
| --- | --- |
| A fake file raises an alert when it is opened | Honeyfile |
| A fake password or key raises an alert when it is used | Honeytoken |
| A fake user account raises an alert when someone uses it | Canary account |
| A whole network of fake systems | Honeynet |
| Only approved programs may run | Application allow list |

Email for our domain:

| The question says | Choose |
| --- | --- |
| Which servers may send it? | Sender Policy Framework (SPF) |
| Does a signature show that it was not changed? | DomainKeys Identified Mail (DKIM) |
| What happens to email that fails these checks, and who gets reports? | Domain-based Message Authentication, Reporting, and Conformance (DMARC) |

**Traps**

- **SIEM or XDR?** A SIEM mainly collects logs and raises alerts. XDR also acts.
- **WAF or IPS?** For attacks on a website, choose the WAF.
- **Prevent or detect?** “Prevent” and “block” point to IPS. “Alert” and “without affecting traffic” point to IDS. A first letter shows the place: N for network (NIDS, NIPS), H for host (HIDS, HIPS), W for wireless (WIPS).

**Practice**

1. A nurse emails a patient list to a private address. The message must be blocked.
2. Laptops without current patches must not get on the office network.
3. A tool must warn about attacks, but must never slow or stop traffic.
4. The security team wants the logs of 40 systems in one place.
5. A manager’s phone is stolen and must be erased.
6. A small office wants a firewall, a content filter and antivirus in one device.

**Answers:** 1 DLP, 2 NAC, 3 IDS, 4 SIEM, 5 MDM, 6 UTM.

## Login and identity

LDAP in the drawing is the Lightweight Directory Access Protocol.

*Diagram: Login and identity: what is needed? (login and identity · 8 steps)*

+ Let an app use your data without giving it your password?
+ Open Authorization · (OAuth)
+ Accept logins from another organisation?
+ Federation
+ Log in once and open many applications?
+ Single sign-on (SSO)
+ Look up users and groups in a company directory?
+ LDAP
+ Log in with no password, and resist phishing?
+ Passkey
+ Ask for a second, different kind of proof?
+ Multifactor · authentication (MFA)
+ Check who a new person really is, before giving an account?
+ Identity proofing
+ Check that users still need their rights?
+ Access review
+ Let an app use your data without giving it your password? → Open Authorization: yes
+ Let an app use your data without giving it your password? → Accept logins from another organisation?: no
+ Accept logins from another organisation? → Federation
+ Accept logins from another organisation? → Log in once and open many applications?
+ Log in once and open many applications? → Single sign-on (SSO)
+ Log in once and open many applications? → Look up users and groups in a company directory?
+ Look up users and groups in a company directory? → LDAP
+ Look up users and groups in a company directory? → Log in with no password, and resist phishing?
+ Log in with no password, and resist phishing? → Passkey
+ Log in with no password, and resist phishing? → Ask for a second, different kind of proof?
+ Ask for a second, different kind of proof? → Multifactor
+ Ask for a second, different kind of proof? → Check who a new person really is, before giving an account?
+ Check who a new person really is, before giving an account? → Identity proofing
+ Check who a new person really is, before giving an account? → Check that users still need their rights?
+ Check that users still need their rights? → Access review

**Traps**

- **SSO or federation?** SSO means one login for many applications. Federation means that one organisation trusts the logins of another. They often work together.
- **OAuth or SAML?** Security Assertion Markup Language (SAML; the objectives write “Assertions”) carries a login from one system to another, often for SSO in companies. OAuth gives an application limited access.
- **Two steps are not always two factors.** A password and a security question are both something you know. MFA needs different kinds: something you know, have or are.

**Practice**

1. A printing website may open your cloud photos, but never sees your password.
2. Staff of a partner company use their own company login on your portal.
3. After the password, staff enter a code from a phone app.
4. Every six months, managers confirm who still needs access to payroll.
5. Before a remote worker gets an account, the company checks a passport.
6. Which standard carries a company login to a web application, as a signed message in Extensible Markup Language (XML)?

**Answers:** 1 OAuth, 2 federation, 3 MFA, 4 access review, 5 identity proofing, 6 SAML.

## Incident response: what comes next?

*Diagram: Incident: what comes next? (incident response · 6 steps)*

+ Is it still unclear whether this is a real incident?
+ Identification
+ Confirmed, but still active or able to spread?
+ Containment
+ Contained, but the malware or the weakness is still there?
+ Eradication
+ Clean, but not yet back in service?
+ Recovery
+ Back in service, but people must still be told?
+ Notification
+ Is all of that finished?
+ Lessons learned and root cause analysis
+ Is it still unclear whether this is a real incident? → Identification: yes
+ Is it still unclear whether this is a real incident? → Confirmed, but still active or able to spread?: no
+ Confirmed, but still active or able to spread? → Containment
+ Confirmed, but still active or able to spread? → Contained, but the malware or the weakness is still there?
+ Contained, but the malware or the weakness is still there? → Eradication
+ Contained, but the malware or the weakness is still there? → Clean, but not yet back in service?
+ Clean, but not yet back in service? → Recovery
+ Clean, but not yet back in service? → Back in service, but people must still be told?
+ Back in service, but people must still be told? → Notification
+ Back in service, but people must still be told? → Is all of that finished?
+ Is all of that finished? → Lessons learned and root cause analysis

The full order in the objectives is: preparation, identification, investigation, containment, negotiation, eradication and recovery, notification, post-incident.

The path leaves out investigation, which comes between identification and containment. It shows eradication and recovery as two steps, but the objectives name them as one phase, “eradication/recovery”. If the question asks for the next phase by name, use this list.

**Traps**

- **Isolate, do not switch off.** Switching off loses the memory, which can hold evidence. Disconnect the network first.
- **Do not reinstall first.** It destroys evidence, and the attack may still spread elsewhere. If the question mentions evidence or a court, copy the memory and disk before you eradicate.
- **Notification can come earlier.** If a question names a legal deadline, the deadline decides.
- **Which evidence first?** The kind that disappears first: memory, then disk, then backups.

**Practice**

1. Ransomware is confirmed on one computer, which is still on the network. What comes next?
2. A user reports a strange pop-up. Nothing else is known.
3. The infected server is isolated. The malware is still on it.
4. All systems run again and all customers were told.
5. You must collect evidence from a running computer. What do you copy first?

**Answers:** 1 containment, 2 identification, 3 eradication, 4 lessons learned, 5 memory.

## Checks and tests

*Diagram: Checks and tests: what must you learn? (checks and tests · 7 steps)*

+ Must an independent outsider confirm compliance?
+ Independent third-party audit
+ What is missing, compared with a required standard?
+ Gap analysis
+ Do our own people check whether rules are followed?
+ Internal audit
+ Can a weakness really be used to break in?
+ Penetration testing
+ Which known weaknesses do our systems have?
+ Vulnerability scan
+ Which flaws are in the code, without running it?
+ Static code analysis
+ Do we pay any outsider who reports a flaw?
+ Bounty program
+ Must an independent outsider confirm compliance? → Independent third-party audit
+ Must an independent outsider confirm compliance? → Do our own people check whether rules are followed?
+ What is missing, compared with a required standard? → Gap analysis: yes
+ What is missing, compared with a required standard? → Must an independent outsider confirm compliance?: no
+ Do our own people check whether rules are followed? → Internal audit
+ Do our own people check whether rules are followed? → Can a weakness really be used to break in?
+ Can a weakness really be used to break in? → Penetration testing
+ Can a weakness really be used to break in? → Which known weaknesses do our systems have?
+ Which known weaknesses do our systems have? → Vulnerability scan
+ Which known weaknesses do our systems have? → Which flaws are in the code, without running it?
+ Which flaws are in the code, without running it? → Static code analysis
+ Which flaws are in the code, without running it? → Do we pay any outsider who reports a flaw?
+ Do we pay any outsider who reports a flaw? → Bounty program

If the answer is a penetration test, the question may ask for its kind:

| The question says | Choose |
| --- | --- |
| The tester gets full information | Known environment |
| The tester gets some information, such as a user account | Partially known environment |
| The tester gets no information | Unknown environment |
| Only public sources, no contact with the target | Passive reconnaissance |
| Port scans or other contact with the target | Active reconnaissance |

**Traps**

- **Scan or penetration test?** A scan finds possible weaknesses. A penetration test proves that they can be used.
- **After a fix, scan again.** The question “what comes next?” after a patch usually means verification.
- **False positive or false negative?** A false positive is reported but not real. A false negative is real but missed, which is worse.

**Practice**

1. Management wants to know what is missing before a certification audit next year.
2. A customer accepts only a report from an outside auditor.
3. The team wants a weekly list of missing patches on all servers.
4. The company wants proof that an attacker could reach the customer database.
5. A tester reads job advertisements and social media to learn about the company.

**Answers:** 1 gap analysis, 2 independent third-party audit, 3 vulnerability scan, 4 penetration testing, 5 passive reconnaissance.

## Company documents

*Diagram: Company documents: what is it for? (governance documents · 7 steps)*

+ Keep the business working during a crisis?
+ Business continuity · plan (BCP)
+ Restore IT systems after a disaster?
+ Disaster recovery · plan (DRP)
+ Give advice that people may choose to follow?
+ Guideline
+ List the exact steps, one by one?
+ Procedure
+ Set the minimum secure settings for every system of one kind?
+ Baseline
+ Give an exact requirement, such as a number or a method?
+ Standard
+ State a general rule from management?
+ Policy
+ Keep the business working during a crisis? → Business continuity: yes
+ Keep the business working during a crisis? → Restore IT systems after a disaster?: no
+ Restore IT systems after a disaster? → Disaster recovery
+ Restore IT systems after a disaster? → Give advice that people may choose to follow?
+ Give advice that people may choose to follow? → Guideline
+ Give advice that people may choose to follow? → List the exact steps, one by one?
+ List the exact steps, one by one? → Procedure
+ List the exact steps, one by one? → Set the minimum secure settings for every system of one kind?
+ Set the minimum secure settings for every system of one kind? → Baseline
+ Set the minimum secure settings for every system of one kind? → Give an exact requirement, such as a number or a method?
+ Give an exact requirement, such as a number or a method? → Standard
+ Give an exact requirement, such as a number or a method? → State a general rule from management?
+ State a general rule from management? → Policy

**Traps**

- **Look for “must” or “should”.** Policies and standards say must. Guidelines say should.
- **Playbook or runbook?** A playbook is the plan for one type of incident. A runbook gives the technical steps of one task.
- **BCP or DRP?** The BCP covers the whole business, including people and work without computers. The DRP covers the technology.

* **A number does not always mean a standard.** How long data must be kept belongs to the data classification and retention policy. What staff may do with company devices belongs to the acceptable use policy (AUP).
* **Benchmark or baseline?** A benchmark is published advice, so it is a guideline. A baseline is the minimum set of secure settings that your company requires for one kind of system.

**Practice**

1. “Passwords must have at least 14 characters.”
2. “We recommend a password manager.”
3. “All staff must protect company information.”
4. “Step 1: open the console. Step 2: select the user. Step 3: reset the password.”
5. During a long power cut, staff take orders on paper from another office.
6. Every new Windows server must start with the same minimum security settings.

**Answers:** 1 standard, 2 guideline, 3 policy, 4 procedure, 5 BCP, 6 baseline.

## Risk treatment

*Diagram: Risk: what does management do? (risk treatment · 4 steps)*

+ Stop the risky activity, or never start it?
+ Avoiding
+ Move the risk to someone else, such as an insurer?
+ Transferring
+ Add controls to make the risk smaller?
+ Mitigating
+ Know the risk, add nothing and record the decision?
+ Accepting
+ Stop the risky activity, or never start it? → Avoiding: yes
+ Stop the risky activity, or never start it? → Move the risk to someone else, such as an insurer?: no
+ Move the risk to someone else, such as an insurer? → Transferring
+ Move the risk to someone else, such as an insurer? → Add controls to make the risk smaller?
+ Add controls to make the risk smaller? → Mitigating
+ Add controls to make the risk smaller? → Know the risk, add nothing and record the decision?
+ Know the risk, add nothing and record the decision? → Accepting

To calculate a risk: single loss expectancy (SLE) is the cost of one event, and annualized rate of occurrence (ARO) is how often it happens per year. Annualized loss expectancy (ALE) = SLE × ARO. Example: 10,000 zł × 0.5 = 5,000 zł per year.

To choose the analysis: a business impact analysis shows which work is critical and what a stop costs. A risk assessment shows what could go wrong and how likely it is.

**Traps**

- **Transfer does not remove responsibility.** The insurer pays, but your reputation still suffers.
- **What remains after controls is residual risk.** Management usually accepts it.
- **Is the control worth its price?** Compare its yearly cost with the drop in ALE.

**Practice**

1. The company closes an old online shop instead of securing it.
2. It buys insurance against ransomware.
3. It adds multifactor authentication to all accounts.
4. A fix costs more than the possible loss. Management signs that nothing will be done.
5. A control costs 15,000 zł a year and lowers the ALE from 20,000 zł to 8,000 zł. Is it worth it?

**Answers:** 1 avoiding, 2 transferring, 3 mitigating, 4 accepting, 5 no: it saves 12,000 zł and costs 15,000 zł.
