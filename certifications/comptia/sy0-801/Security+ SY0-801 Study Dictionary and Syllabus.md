# Security+ SY0-801: Study Dictionary and Syllabus

25 Dec 2026 · @Den

## Syllabus and how to use it

Learn one week’s section at a time, in the same order as your [8-week course](Security+%20SY0-801%20Free%208-Week%20Self-Study%20Course.md). Terms marked **(new)** were not named in the SY0-701 outline, so older materials may skip them. Terms marked (extra) are not named under any objective but are worth knowing. Each week ends with a second table of supporting terms: learn the main tables first.

| Week | Exam domain | Weight | Objectives | You are done when you can |
| --- | --- | --- | --- | --- |
| 1 | 1.0 General Security Concepts | 16% | 1.1–1.3 | Classify any control by category and type; choose between hashing, encryption and signing |
| 2 | 2.0 Threats, Vulnerabilities, and Attacks | 24% (with week 3) | 2.1–2.4 | Match an actor to a motive and a vector to a weakness |
| 3 | 2.0, continued |  | 2.5–2.6 | Name the attack from its symptoms, including artificial intelligence (AI) attacks |
| 4 | 3.0 Security Architecture | 19% | 3.1–3.4 | Choose an architecture, a data protection method and a recovery site for a scenario |
| 5 | 4.0 Security Operations | 27% (with week 6) | 4.1–4.3, 4.5 | Pick the control that fixes a problem; choose an access model |
| 6 | 4.0, continued |  | 4.4, 4.6–4.8 | Put incident steps in order; pick the right log or tool |
| 7 | 5.0 Security Program Management and Oversight | 14% | 5.1–5.6 | Calculate annualized loss expectancy (ALE); tell the agreements, policies and audits apart |
| 8 | Review |  | All | Explain every pair in the confusion table without looking |

For each week:

1. Cover the meaning column and explain each term aloud in English, because the exam wording is English.
2. Uncover it and mark the ones you missed.
3. Turn only the missed terms into flashcards, written as scenarios.
4. Repeat the missed terms after 1, 3 and 7 days.

## Week 1: General Security Concepts (16%)

### 1.1 Security concepts and controls

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Confidentiality | poufność | Only authorised people can read the data |
| Integrity | integralność | Data has not been changed without permission |
| Availability | dostępność | Systems and data work when needed |
| Authentication | uwierzytelnianie | Proving who you are |
| Authorization | autoryzacja | What you are allowed to do once authenticated |
| Accounting | rozliczanie (rejestrowanie działań) | Recording what you did |
| Non-repudiation | niezaprzeczalność | You cannot deny an action; digital signatures provide it |
| Defense in depth | ochrona warstwowa | Several different layers, so one failure is not fatal |
| Zero Trust | zerowe zaufanie | Verify every request; location on the network earns no trust |
| Least privilege | zasada najmniejszych uprawnień | Only the access the job requires |
| Technical control | zabezpieczenie techniczne | Enforced by technology: firewall, encryption |
| Managerial control | zabezpieczenie zarządcze | Direction and oversight: risk assessment, policy |
| Operational control | zabezpieczenie operacyjne | Carried out by people: training, guard patrols |
| Physical control | zabezpieczenie fizyczne | Protects the place: fence, lock, bollard |
| Preventive | zapobiegawcze | Stops the event before it happens |
| Deterrent | odstraszające | Discourages the attacker: warning sign |
| Detective | wykrywające | Notices the event: log review, camera |
| Corrective | korygujące | Repairs the damage: restore from backup |
| Compensating | kompensujące | Substitute when the ideal control is not possible |
| Directive | nakazowe | Tells people what to do: policy |

### 1.2 Change management

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Change advisory board (CAB) **(new)** | komitet ds. zmian | Group that reviews and approves changes |
| Impact analysis | analiza wpływu | What the change could break, and for whom |
| Backout plan | plan wycofania | Steps to return to the previous state |
| Fail forward **(new)** | naprawa w przód | Fix the failed change in place instead of rolling back |
| Maintenance window | okno serwisowe | Agreed time for disruptive work |
| Standard operating procedure (SOP) | standardowa procedura operacyjna | Fixed steps for a routine task |
| Dependency | zależność | Something a system needs in order to work; check what relies on your change |
| Legacy application | aplikacja przestarzała | Old software that may break on update |
| Version control | kontrola wersji | History of who changed what, with the option to revert |

### 1.3 Cryptography

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Symmetric encryption | szyfrowanie symetryczne | One shared key; fast; Advanced Encryption Standard (AES) |
| Asymmetric encryption | szyfrowanie asymetryczne | Public and private key pair; slower; Rivest-Shamir-Adleman (RSA), elliptic curve cryptography (ECC) |
| Key exchange | wymiana kluczy | Agreeing a shared key safely; Diffie-Hellman |
| Hashing | haszowanie (obliczanie skrótu) | One-way fingerprint that proves integrity; Secure Hash Algorithm, 256-bit (SHA-256) |
| Salting | solenie | Random value added before hashing; defeats rainbow tables |
| Digital signature | podpis cyfrowy | Hash signed with the sender’s private key |
| Public key infrastructure (PKI) | infrastruktura klucza publicznego | System that issues and manages certificates |
| Certificate authority (CA) | urząd certyfikacji | Trusted party that signs certificates |
| Root of trust | źródło zaufania | Starting point that everything else is verified against |
| Certificate signing request (CSR) | żądanie podpisania certyfikatu | Your public key and identity, sent to a CA |
| Certificate revocation list (CRL) | lista unieważnionych certyfikatów | Downloaded list of revoked certificates |
| Online Certificate Status Protocol (OCSP) | protokół sprawdzania statusu certyfikatu | Live check of one certificate |
| Self-signed certificate | certyfikat samopodpisany | Signed by its own owner; not trusted by default |
| Wildcard certificate | certyfikat wieloznaczny | Covers all first-level subdomains: \*.example.com |
| Key escrow | depozyt kluczy | A third party holds a copy of the key |
| Obfuscation | zaciemnianie | Making data or code hard to understand; not encryption |
| Encryption level | poziom szyfrowania | Full disk, partition, file, volume, database or record |

### Week 1: supporting terms

| Obj. | Term | Po polsku | Meaning |
| --- | --- | --- | --- |
| 1.1 | Confidentiality, integrity, availability (CIA) | triada CIA | The three basic security goals |
| 1.1 | Authentication, authorization, accounting (AAA) | uwierzytelnianie, autoryzacja, rozliczanie | Prove identity, grant rights, record activity |
| 1.3 | Public key / private key | klucz publiczny / prywatny | Shared openly / kept secret; a linked pair |
| 1.3 | Key length | długość klucza | Size in bits; for the same algorithm, longer is stronger |
| 1.3 | Third-party certificate | certyfikat zewnętrznego urzędu | Issued by an outside certificate authority that others already trust |
| 1.3 | Transport encryption | szyfrowanie transmisji | Protects data while it crosses a network |
| 1.3 | Transport Layer Security (TLS) **(extra)** | bezpieczeństwo warstwy transportowej | Encrypts connections such as HTTPS |
| 1.3 | Internet Protocol Security (IPsec) **(extra)** | zabezpieczenia protokołu IP | Encrypts and authenticates IP traffic; common in VPNs |
| 1.3 | Hardware security module (HSM) **(extra)** | sprzętowy moduł bezpieczeństwa | Dedicated device that stores and uses keys |
| 1.3 | Trusted Platform Module (TPM) **(extra)** | moduł zaufanej platformy | Chip in a computer that protects keys and checks startup |

## Week 2: Threats, actors, vectors, vulnerabilities (24% with week 3)

### 2.1 Threats and vulnerabilities

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Threat | zagrożenie | Something that could cause harm |
| Vulnerability | podatność | Weakness a threat can use |
| Likelihood and impact | prawdopodobieństwo i skutek | How probable, and how bad; together they rate risk |
| Threat feed | źródło danych o zagrożeniach | Stream of current indicators and threat data |
| Common Vulnerabilities and Exposures (CVE) | identyfikator podatności | Unique ID for one publicly known flaw |
| Common Vulnerability Scoring System (CVSS) | system oceny podatności | Severity score from 0 to 10 |
| Exploit Prediction Scoring System (EPSS) | system prognozowania wykorzystania podatności | Probability, from 0 to 1, that a flaw will be exploited in the next 30 days |
| Known Exploited Vulnerabilities (KEV) catalog | katalog znanych wykorzystywanych podatności | List of flaws confirmed as exploited, kept by the US Cybersecurity and Infrastructure Security Agency (CISA); fix these first |
| Prioritization | priorytetyzacja | Fix order based on severity, exposure and asset value |

### 2.2 Threat actors

| Term | Po polsku | Meaning |
| --- | --- | --- |
| State-sponsored actor | aktor państwowy | Well funded and patient; espionage |
| Organized crime | przestępczość zorganizowana | Motivated by money; ransomware |
| Hacktivist | haktywista | Political or ideological cause |
| Insider | osoba z wewnątrz | Already has legitimate access |
| Accidental insider **(new)** | nieumyślny sprawca | Causes harm by mistake |
| Unskilled attacker | niewykwalifikowany napastnik | Uses other people’s tools |
| Competitor **(new)** | konkurent | Wants intellectual property or advantage |
| Terrorist **(new)** | terrorysta | Wants fear and chaos |

### 2.3 Threat vectors

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Advanced persistent threat (APT) | zaawansowane trwałe zagrożenie | Skilled attacker who stays hidden for a long time |
| Rich Communication Services (RCS) **(new)** | usługi RCS | Successor to Short Message Service (SMS); also carries phishing |
| Quick response (QR) code **(new)** | kod QR | Hides a malicious link from the eye and from filters |
| Fake CAPTCHA **(new)** | fałszywa CAPTCHA | Tricks the user into running a command. CAPTCHA = Completely Automated Public Turing test to tell Computers and Humans Apart |
| Embedded macro **(new)** | makro w dokumencie | Code inside an Office file |
| Browser extension **(new)** | rozszerzenie przeglądarki | Can read pages, cookies and passwords |
| Session token **(new)** | token sesji | Whoever steals it is logged in as you |
| Living off the land **(new)** | użycie wbudowanych narzędzi | Attack with trusted system tools such as PowerShell |
| Supply chain | łańcuch dostaw | Attack through a vendor, managed service provider (MSP), software as a service (SaaS) or logistics provider |
| Watering hole | wodopój | Infecting a site the victims already visit |
| Impersonation | podszywanie się | Pretending to be a contractor, visitor or colleague |
| Access vestibule | śluza osobowa | Two doors that stop tailgating |
| Operational technology (OT) **(new)** | technologia operacyjna | Systems that control physical processes |
| Near-field communication (NFC) and radio frequency (RF) **(new)** | komunikacja zbliżeniowa i radiowa | Wireless signals that can be intercepted or cloned; NFC works within centimetres |

### 2.4 Vulnerability types and attack surfaces

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Unsupported system | system bez wsparcia | Vendor no longer issues patches |
| Race condition: time-of-check (TOC) / time-of-use (TOU) | sytuacja wyścigu | State changes between the check and the use |
| Hardcoded secret **(new)** | sekret zapisany w kodzie | Password or key left in source code |
| Unsafe exception handling **(new)** | niebezpieczna obsługa wyjątków | Errors reveal data or leave the system open |
| Zero-day | luka dnia zerowego | Exploited before a patch exists |
| Virtual machine (VM) escape | ucieczka z maszyny wirtualnej | Breaking out of a guest into the host |
| Stale credentials **(new)** | nieaktualne poświadczenia | Accounts that still work after they are needed |
| Rogue device **(new)** | nieautoryzowane urządzenie | Unapproved hardware on the network |
| Shadow IT | nieautoryzowane IT | Staff using tools IT has not approved |
| Misconfiguration | błędna konfiguracja | Unsafe settings or defaults |
| Public object storage **(new)** | publiczny magazyn obiektów | Cloud bucket open to everyone |
| Public repository **(new)** | publiczne repozytorium | Exposed code, often with secrets in it |
| Large language model (LLM) as attack surface **(new)** | model językowy jako powierzchnia ataku | Inputs, tools and data of an artificial intelligence (AI) system can be abused |

### Week 2: supporting terms

| Obj. | Term | Po polsku | Meaning |
| --- | --- | --- | --- |
| 2.1 | Intelligence sources | źródła informacji o zagrożeniach | Vendors, public sources and sharing groups |
| 2.1 | Threat life cycle **(new)** | cykl życia zagrożenia | Stages of a threat from appearance to resolution |
| 2.1 | Common Weakness Enumeration (CWE) **(extra)** | katalog typów słabości | Lists types of weakness, not individual flaws |
| 2.1 | National Vulnerability Database (NVD) **(extra)** | krajowa baza podatności USA | US database that adds detail to CVE entries |
| 2.3 | Internet of Things (IoT) | internet rzeczy | Connected cameras, sensors and printers, often poorly secured |
| 2.3 | Session key **(new)** | klucz sesji | Temporary key for one session; theft exposes its traffic |
| 2.3 | Cookie **(new)** | plik cookie | Site data kept by the browser; may hold a session token |
| 2.3 | JavaScript **(new)** | JavaScript | Code run by the browser; can be malicious |
| 2.3 | Rich Text Format (RTF) **(new)** | format RTF | Document format that can carry an exploit |
| 2.3 | Remote desktop **(new)** | pulpit zdalny | Controls a computer remotely; dangerous if open to the internet |
| 2.3 | Virtual Network Computing (VNC) **(new)** | zdalny pulpit VNC | Remote screen control across platforms |
| 2.3 | Infrastructure / virtualized devices | urządzenia infrastruktury / zwirtualizowane | Physical or virtual routers, switches and firewalls used as entry points |
| 2.3 | Trusted device | zaufane urządzenie | Approved device that an attacker can misuse |
| 2.3 | Malicious Universal Serial Bus (USB) device | złośliwe urządzenie USB | Delivers malware or types commands |
| 2.3 | Bluetooth | Bluetooth | Short-range wireless link that can be attacked |
| 2.3 | Software bill of materials (SBOM) **(extra)** | wykaz składników oprogramowania | List of the components inside a program |
| 2.4 | Unpatched / obsolete / unmanaged system | system niezałatany / przestarzały / niezarządzany | Missing updates / outdated / outside IT control |
| 2.4 | Ports and services | porty i usługi | Open network entry points; close unused ones |
| 2.4 | Malicious update | złośliwa aktualizacja | Harmful code delivered as a normal update |
| 2.4 | Virtualization vulnerability | podatność wirtualizacji | Weakness in virtual machines or the software that runs them |
| 2.4 | Cryptographic vulnerability | podatność kryptograficzna | Weak algorithm, short key or poor key handling |
| 2.4 | Identity provider **(new)** | dostawca tożsamości | Service that verifies users for other applications |

## Week 3: Indicators of attack and AI threats

### 2.5 Malware and physical attacks

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Virus | wirus | Attaches to a file; needs a user to run it |
| Worm | robak | Spreads by itself across a network |
| Trojan | koń trojański | Looks useful, hides malicious code |
| Ransomware | oprogramowanie wymuszające okup | Encrypts or steals data and demands payment |
| Rootkit | rootkit | Hides deep in the system |
| Keylogger | rejestrator klawiszy | Records keystrokes |
| Logic bomb | bomba logiczna | Triggers on a date or an event |
| Fileless malware **(new)** | złośliwe oprogramowanie bezplikowe | Runs in memory and leaves few files |
| Tailgating | wejście za kimś | Following an authorised person through a door |
| Shoulder surfing | podglądanie przez ramię | Watching a screen or keyboard |
| Skimming | skimming | Copying card data with a hidden reader |

### 2.5 Network and application attacks

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Distributed denial of service (DDoS) | rozproszona odmowa usługi | Many sources flood one target |
| On-path attack | atak pośrednika | Attacker sits between two parties |
| Protocol downgrade | wymuszenie słabszego protokołu | Forces an older, weaker version |
| Spoofing | fałszowanie tożsamości | Faking an address or sender |
| Domain Name System (DNS) cache poisoning | zatruwanie pamięci DNS | False DNS record sends users to the wrong site |
| Injection | wstrzyknięcie | Input is executed as a command: Structured Query Language (SQL) injection |
| Buffer overflow | przepełnienie bufora | Writing past the memory reserved |
| Directory traversal | przechodzenie po katalogach | ../ in a request reaches hidden files |
| Request forgery | fałszowanie żądań | Cross-site request forgery (CSRF) abuses the user’s browser; server-side request forgery (SSRF) abuses the server |
| Replay | atak powtórzeniowy | Reusing captured valid traffic |
| Privilege escalation | eskalacja uprawnień | Gaining higher rights than granted |

### 2.5 Social engineering and credential attacks

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Spear phishing **(new)** | ukierunkowany phishing | Aimed at a specific person or group |
| Whaling **(new)** | phishing na kierownictwo | Aimed at executives |
| Smishing | phishing przez SMS | By text message |
| Vishing | phishing głosowy | By voice call |
| Quishing **(new)** | phishing przez kod QR | By QR code |
| Deepfake **(new)** | deepfake | AI-made fake voice or video |
| Password spraying | rozpylanie haseł | One common password against many accounts |
| Brute force | atak siłowy | Many passwords against one account |
| User enumeration **(new)** | wyliczanie użytkowników | Learning which usernames exist |
| Multifactor authentication (MFA) bypass **(new)** | obejście MFA | Push fatigue, or stealing the session token |

### 2.5 Indicators of compromise

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Indicator of compromise (IoC) | wskaźnik kompromitacji | Evidence of an attack: hash, Internet Protocol (IP) address, domain |
| Impossible travel | niemożliwa podróż | Logins from two distant places too close in time |
| Concurrent sessions | równoczesne sesje | One account active in several places |
| Account lockout | blokada konta | Often a sign of password guessing |
| Log manipulation **(new)** | manipulacja logami | Missing or altered entries that hide the attacker |
| Excessive resource use | nadmierne zużycie zasobów | High central processing unit (CPU) load can mean cryptomining; high traffic, exfiltration |

### 2.6 Artificial intelligence (AI) threats (entire objective is new)

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Model manipulation | manipulacja modelem | Changing how the model behaves |
| Poisoning | zatruwanie danych | Corrupting training data |
| Prompt injection | wstrzyknięcie promptu | Input that overrides the system’s instructions |
| Jailbreaking | obejście zabezpieczeń modelu | Getting a model to break its own safety rules |
| Evasion | unikanie wykrycia | Input crafted so the model misclassifies it |
| Hallucination | halucynacja | Confident but false output |
| Bias | stronniczość | Systematically unfair results |
| Explainability | wyjaśnialność | Being able to say why the model decided something |
| Data loss | utrata danych | Sensitive data leaks through prompts or answers |
| Privacy | prywatność | Personal data used or exposed without a proper basis |
| Ethical considerations | kwestie etyczne | Whether the use is fair and responsible |
| Session hijacking | przejęcie sesji | Taking over a user’s AI session |
| Code execution | wykonanie kodu | Model output or a connected tool runs hostile code |

### Week 3: supporting terms

| Obj. | Term | Po polsku | Meaning |
| --- | --- | --- | --- |
| 2.5 | Phishing | phishing | Fraudulent message that steals data or delivers malware |
| 2.5 | Spyware | oprogramowanie szpiegujące | Secretly collects user activity and data |
| 2.5 | Adware | oprogramowanie reklamowe | Shows unwanted advertising; may track the user |
| 2.5 | Sniffing | podsłuchiwanie ruchu | Capturing network traffic to read it |
| 2.5 | Rogue access point or server | nieautoryzowany punkt lub serwer | Imitates a real one to catch users’ traffic |
| 2.5 | Forced entry | włamanie fizyczne | Breaking a door, lock or window |
| 2.5 | Malicious process | złośliwy proces | Running program that shows a compromise |
| 2.5 | File system artifact **(new)** | artefakt systemu plików | File trace left by an attack |
| 2.5 | Timestamp **(new)** | znacznik czasu | When something happened; can be falsified |
| 2.5 | Plaintext string **(new)** | ciąg w postaci jawnej | Readable text in a file that hints at what it does |
| 2.5 | Denial of service (DoS) **(extra)** | odmowa usługi | Makes a service unavailable; from one source, unlike DDoS |
| 2.5 | Cross-site scripting (XSS) **(extra)** | skrypty międzywitrynowe | Malicious script runs in another user’s browser |
| 2.5 | Credential stuffing **(extra)** | użycie wykradzionych poświadczeń | Tries leaked username and password pairs on other sites |
| 2.5 | Pretexting **(extra)** | wyłudzanie pod pretekstem | Invented story used to win trust |
| 2.5 | Typosquatting **(extra)** | rejestrowanie podobnych domen | Misspelled domain that imitates a real one |

## Week 4: Security Architecture (19%)

### 3.1 Architecture models

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Public, private, hybrid cloud | chmura publiczna, prywatna, hybrydowa | Shared, dedicated, or a mix of both |
| Community cloud **(new)** | chmura społecznościowa | Shared by organisations with the same needs |
| Multicloud | wiele chmur | Using several providers at once |
| Shared responsibility | współdzielona odpowiedzialność | Provider secures the cloud; you secure what you put in it |
| Serverless | architektura bezserwerowa | You run code; the provider runs the servers |
| Microservices | mikrousługi | Small services that talk through application programming interfaces (APIs) |
| Infrastructure as Code (IaC) | infrastruktura jako kod | Environments built from versioned files |
| Air-gapped network | sieć odizolowana fizycznie | No connection to other networks |
| Logical segmentation | segmentacja logiczna | Separation by configuration: virtual local area network (VLAN) |
| Data sovereignty | suwerenność danych | Data is subject to the law of the country where it sits |
| Scalability | skalowalność | Growing capacity with demand |

### 3.2 Securing infrastructure

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Security zone | strefa bezpieczeństwa | Network area with one trust level |
| Attack surface | powierzchnia ataku | Everything an attacker could reach |
| Device health **(new)** | stan urządzenia | Zero Trust check of patches and settings before access |
| Virtual private network (VPN) and tunneling | VPN i tunelowanie | Protected path across an untrusted network |
| Security Service Edge (SSE) **(new)** | brzegowe usługi bezpieczeństwa | Cloud-delivered web, software as a service (SaaS) and private access security |
| Out-of-band management **(new)** | zarządzanie poza pasmem | Separate admin channel that works when the main network fails |
| Group Managed Service Account (gMSA) **(new)** | grupowe zarządzane konto usługi | Windows service account with automatic password rotation |
| Privilege creep **(new)** | narastanie uprawnień | Old rights pile up as people change roles |
| Fail open / fail closed | awaria w stanie otwartym / zamkniętym | On failure, allow traffic (availability) or block it (security) |

### 3.3 Data protection

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Structured / unstructured data **(new)** | dane ustrukturyzowane / nieustrukturyzowane | Database rows, or free files and emails |
| At rest, in transit, in use | w spoczynku, w tranzycie, w użyciu | Stored, moving, or being processed in memory |
| Masking | maskowanie | Hides part of a value: \*\*\*\* 1234 |
| Tokenization | tokenizacja | Swaps a value for a token; the original sits in a vault |
| Deidentification **(new)** | deidentyfikacja | Removes what links data to a person |
| Data transposition **(new)** | transpozycja danych | Reorders values so the original is not readable |
| Data owner | właściciel danych | Accountable; sets classification |
| Data custodian | opiekun techniczny danych | Runs storage, backups and protection |
| Data steward | steward danych | Looks after quality and correct use |
| Data operator **(new)** | operator danych | Works with the data day to day |
| Data controller | administrator danych | Decides why and how personal data is processed |
| Data processor / subprocessor **(subprocessor is new)** | podmiot przetwarzający / podprzetwarzający | Processes on behalf of the controller / the processor |
| Marking and labeling **(new)** | oznaczanie | Shows how the data must be handled |
| Geofencing **(new)** | geofencing | Rules that depend on location |
| Data life cycle **(new)** | cykl życia danych | Create, manage, distribute, retain, dispose |

### 3.4 Resilience and recovery

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Hot site | ośrodek gorący | Ready almost at once; most expensive |
| Warm site | ośrodek ciepły | Equipment in place; data needs restoring |
| Cold site | ośrodek zimny | Space and power only; slowest and cheapest |
| Load balancing | równoważenie obciążenia | Spreads traffic over several servers |
| Clustering | klastrowanie | Servers act as one and take over for each other |
| Autoscaling **(new)** | automatyczne skalowanie | Adds or removes capacity by itself |
| Platform diversity | różnorodność platform | Different vendors, so one flaw does not hit all |
| Uninterruptible power supply (UPS) | zasilacz awaryjny | Short battery power; bridges to the generator |
| Redundant power supply (RPS) **(new)** | nadmiarowy zasilacz | Second supply in the device |
| Immutable backup **(new)** | niezmienna kopia zapasowa | Cannot be altered, even by ransomware |
| Restoration testing **(new)** | test odtwarzania | Proves the backup really works |
| Recovery time objective (RTO) | docelowy czas odtworzenia | Longest acceptable downtime |
| Recovery point objective (RPO) | docelowy punkt odtworzenia | Most data, measured in time, you can afford to lose |
| Mean time to repair (MTTR) | średni czas naprawy | Average time to repair |
| Mean time between failures (MTBF) | średni czas między awariami | Average working time between failures |

### Week 4: supporting terms

| Obj. | Term | Po polsku | Meaning |
| --- | --- | --- | --- |
| 3.1 | On-premises infrastructure | infrastruktura lokalna | Equipment the organisation runs on its own site |
| 3.1 | Physical segmentation | segmentacja fizyczna | Separation with different hardware and cabling |
| 3.1 | Proprietary / open source **(new)** | oprogramowanie własnościowe / otwarte | Vendor-controlled code / publicly available code |
| 3.1 | Resilience | odporność | Ability to keep working or recover after a failure |
| 3.2 | Device placement | rozmieszczenie urządzeń | Where a security device sits in the network |
| 3.2 | Application access control **(new)** | kontrola dostępu do aplikacji | Decides who or what may use each application |
| 3.2 | End-to-end encrypted messaging **(new)** | komunikacja szyfrowana od końca do końca | Only sender and recipient can read the messages |
| 3.2 | Secure Access Service Edge (SASE) **(extra)** | brzegowa usługa bezpiecznego dostępu | SSE plus wide-area networking, delivered from the cloud |
| 3.3 | Data classifications | klasyfikacja danych | Labels that set protection: public, sensitive, confidential, restricted, critical, secret, top secret |
| 3.3 | Filtering **(new)** | filtrowanie | Blocks or removes data that should not pass |
| 3.3 | Data location / placement | lokalizacja / rozmieszczenie danych | Where data is stored, physically and logically |
| 3.3 | Personal, health and child data | dane osobowe, zdrowotne i dzieci | Regulated data that needs extra protection |
| 3.3 | Intellectual property | własność intelektualna | Owned ideas: designs, code, trade secrets |
| 3.4 | High availability | wysoka dostępność | Design that keeps downtime very low |
| 3.4 | Failover | przełączenie awaryjne | Switching to a standby system when one fails |
| 3.4 | Parallel processing test | test przetwarzania równoległego | Recovery system runs beside production to prove it works |
| 3.4 | Capacity planning | planowanie pojemności | Enough people, technology and infrastructure for future demand |
| 3.4 | Power generator | agregat prądotwórczy | Long-term power during an outage |
| 3.4 | Surge protector **(new)** | ochronnik przeciwprzepięciowy | Shields equipment from voltage spikes |
| 3.4 | Backup scope **(new)** | zakres kopii zapasowej | What the backup includes |

## Week 5: Mitigations, assets, vulnerabilities, identity (27% with week 6)

### 4.1 Mitigating controls

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Hardening | utwardzanie | Removing services, defaults and rights that are not needed |
| Sandboxing | piaskownica | Running suspicious code in isolation |
| Honeypot / honeynet | pułapka / sieć pułapek | Fake system, or a network of them |
| Honeyfile / honeytoken | plik-pułapka / token-pułapka | Fake file or data that raises an alert when used |
| Canary account **(new)** | konto-pułapka | Fake account; any login is suspicious |
| Mobile device management (MDM) | zarządzanie urządzeniami mobilnymi | Enforces settings and remote wipe |
| Allow list / block list | lista dozwolonych / blokowanych | Only listed items run / listed items do not run |
| Intrusion detection system (IDS) | system wykrywania włamań | Alerts only |
| Intrusion prevention system (IPS) | system zapobiegania włamaniom | Sits inline and blocks |
| Wireless intrusion prevention system (WIPS) **(new)** | bezprzewodowy system zapobiegania włamaniom | Detects and blocks rogue access points |
| Web application firewall (WAF) | zapora aplikacji webowych | Layer 7; stops SQL injection and cross-site scripting (XSS) |
| Unified threat management (UTM) | zintegrowana ochrona | Many security functions in one device |
| Rate limiting **(new)** | ograniczanie liczby żądań | Slows brute force and floods |
| Data loss prevention (DLP) | zapobieganie wyciekom danych | Stops sensitive data from leaving |
| Endpoint detection and response (EDR) / extended detection and response (XDR) | wykrywanie i reagowanie na punktach końcowych / rozszerzone wykrywanie i reagowanie | Endpoints only / endpoints plus network, cloud, email |
| Network access control (NAC) | kontrola dostępu do sieci | Checks a device before it joins |
| 802.1X | standard 802.1X | Port-based login to the network, usually with Remote Authentication Dial-In User Service (RADIUS) |
| Captive portal **(new)** | portal przechwytujący | Web page shown before network access |
| Secrets scanning **(new)** | skanowanie sekretów | Finds keys and passwords in code |
| Input validation | walidacja danych wejściowych | Accepts only expected input |
| Static code analysis | statyczna analiza kodu | Checks code without running it |
| Code signing | podpisywanie kodu | Proves who published it and that it is unchanged |
| Sender Policy Framework (SPF) | lista serwerów uprawnionych do wysyłki | Lists servers allowed to send for a domain |
| DomainKeys Identified Mail (DKIM) | podpis kryptograficzny poczty | Signs the message |
| Domain-based Message Authentication, Reporting, and Conformance (DMARC) | polityka uwierzytelniania poczty domeny | Says what to do when neither SPF nor DKIM passes for the sender’s domain; sends reports |
| Brand Indicators for Message Identification (BIMI) **(new)** | logo marki przy wiadomości | Shows a brand logo on authenticated mail |
| Security-Enhanced Linux (SELinux) | SELinux | Mandatory access control for Linux |

### 4.2 Asset management

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Asset life cycle | cykl życia zasobu | Plan, acquire, assign, track, dispose |
| Asset inventory | spis zasobów | You cannot protect what you do not know about |
| Sanitization | trwałe usuwanie danych | Wiping data so it cannot be recovered |
| Decommissioning | wycofanie z użycia | Retiring an asset safely, with proof of destruction |

### 4.3 Vulnerability management

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Vulnerability scan | skanowanie podatności | Finds weaknesses; does not exploit them |
| False positive / false negative | fałszywy alarm / przeoczenie | Reported but not real / real but not reported |
| IP address management (IPAM) **(new)** | zarządzanie adresami IP | Tracks addresses; helps find unknown devices |
| Cloud security posture management (CSPM) **(new)** | zarządzanie bezpieczeństwem chmury | Finds cloud misconfigurations |
| Remediation and verification | naprawa i weryfikacja | Fix, then rescan to prove it |
| Bug bounty | program nagród za błędy | Pays outsiders for reported flaws |
| Responsible disclosure | odpowiedzialne ujawnianie | Tell the vendor first and allow time to fix |

### 4.5 Identity and access management

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Provisioning / deprovisioning | nadawanie / odbieranie dostępu | Creating access for joiners, removing it for leavers |
| Identity proofing | potwierdzanie tożsamości | Checking the person is real before giving an account |
| Federation | federacja tożsamości | One organisation trusts another’s logins |
| Single sign-on (SSO) | jednokrotne logowanie | One login for many applications |
| Security Assertion Markup Language (SAML) | język wymiany potwierdzeń tożsamości | Extensible Markup Language (XML)-based SSO, common in companies |
| Open Authorization (OAuth) | delegowanie uprawnień aplikacjom | Delegated authorization, not authentication |
| Lightweight Directory Access Protocol (LDAP) | protokół dostępu do katalogu | Protocol for querying a directory |
| Multifactor authentication (MFA) | uwierzytelnianie wieloskładnikowe | Two or more different kinds of factor |
| Hard token / soft token | token sprzętowy / programowy | Physical key / phone app |
| Passkey **(new)** | klucz dostępu | Key pair on your device; resists phishing |
| Emergency access account **(new)** | konto awaryjne | “Break glass” account, closely monitored |
| Role-based access control (RBAC) | dostęp oparty na rolach | By job role |
| Rule-based access | dostęp oparty na regułach | By system rules, for everyone |
| Mandatory access control (MAC) | obowiązkowa kontrola dostępu | Labels and clearance; users cannot change it |
| Discretionary access control (DAC) | uznaniowa kontrola dostępu | The owner of the file decides |
| Just-in-time access | dostęp tylko na czas potrzeby | Rights granted only for the time needed |
| Access review **(new)** | przegląd uprawnień | Regular check that access is still justified |

### Week 5: supporting terms

| Obj. | Term | Po polsku | Meaning |
| --- | --- | --- | --- |
| 4.1 | Network-based IDS / IPS (NIDS / NIPS) | sieciowy system wykrywania / zapobiegania włamaniom | Watches network traffic: alerts / blocks |
| 4.1 | Host-based IDS / IPS (HIDS / HIPS) | hostowy system wykrywania / zapobiegania włamaniom | Watches one computer: alerts / blocks |
| 4.1 | Layer 4 / Layer 7 firewall | zapora warstwy 4 / 7 | Filters by ports and connections / by application content |
| 4.1 | Content filter | filtr treści | Blocks unwanted websites or content |
| 4.1 | Centralized proxy | centralny serwer proxy | Checks all users’ web traffic in one place |
| 4.1 | Antivirus | program antywirusowy | Detects and removes known malware |
| 4.1 | Application control | kontrola aplikacji | Limits which programs may run |
| 4.1 | Endpoint posture **(new)** | stan i zgodność urządzenia | Whether a device meets security requirements |
| 4.1 | Secure cookie | bezpieczny plik cookie | Cookie sent only over HTTPS |
| 4.1 | Group Policy | zasady grupy | Central Windows settings for users and computers |
| 4.1 | Deception technology | technologia zwodzenia | Decoys that expose or delay attackers |
| 4.1 | Dynamic code analysis **(extra)** | dynamiczna analiza kodu | Tests a program while it runs |
| 4.3 | Source code review **(new)** | przegląd kodu źródłowego | Examining code to find flaws |
| 4.3 | Penetration test | test penetracyjny | Authorised attack that proves weaknesses can be exploited |
| 4.3 | Severity assessment | ocena istotności | Judging how serious a vulnerability is |
| 4.5 | Privileged account | konto uprzywilejowane | Account with administrator-level rights |
| 4.5 | Service account | konto usługi | Used by an application, not a person |
| 4.5 | Global / local account | konto globalne / lokalne | Valid across the domain / on one machine |
| 4.5 | One-time password (OTP) | hasło jednorazowe | Code valid for one login or a short time |
| 4.5 | Biometrics | biometria | Login by fingerprint, face or a similar trait |
| 4.5 | Backup code **(new)** | kod zapasowy | Saved code for when the MFA device is unavailable |
| 4.5 | Time-based access | dostęp zależny od czasu | Access allowed only during set hours |
| 4.5 | Passwordless | logowanie bez hasła | Login with a key or biometric instead |
| 4.5 | Password manager | menedżer haseł | Encrypted store for unique passwords; also a valuable target (2.3) |
| 4.5 | Password complexity / reuse / expiration / age | złożoność / ponowne użycie / wygasanie / wiek hasła | Rules on composition, repetition and lifetime |
| 4.5 | Compromised credential monitoring **(new)** | monitorowanie wycieku poświadczeń | Checks whether passwords appear in known breaches |
| 4.5 | Account auditing | audyt kont | Reviewing accounts, their rights and activity |
| 4.5 | Attribute-based access control (ABAC) **(extra)** | kontrola dostępu oparta na atrybutach | Decides by user, device, location and time |
| 4.5 | Privileged access management (PAM) **(extra)** | zarządzanie dostępem uprzywilejowanym | Controls and records administrator access |
| 4.5 | Separation of duties **(extra)** | rozdział obowiązków | No one person controls a whole critical process |

## Week 6: Monitoring, automation, incidents, investigation

### 4.4 Alerting and monitoring

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Security information and event management (SIEM) | system zarządzania zdarzeniami | Collects and correlates logs, raises alerts |
| Log aggregation | agregacja logów | Bringing logs into one place |
| Alert tuning | dostrajanie alertów | Cutting false positives |
| Benchmark | wzorzec konfiguracji | Recommended secure settings: Center for Internet Security (CIS) |
| Agent / agentless | z agentem / bez agenta | Software on the host, or remote checks |
| Simple Network Management Protocol (SNMP) | protokół zarządzania siecią | Monitors network devices; use version 3 |
| Syslog **(new)** | syslog | Standard way to send log messages |
| NetFlow | NetFlow | Who talked to whom and how much; no content |
| Packet analyzer **(new)** | analizator pakietów | Full content of traffic: Wireshark |
| Port mirroring **(new)** | kopiowanie ruchu z portu | Copies switch traffic to a monitoring tool |
| Security Content Automation Protocol (SCAP) | protokół automatyzacji kontroli bezpieczeństwa | Standard format for automated security checks |

### 4.6 Automation and orchestration

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Automation | automatyzacja | One task runs without a person |
| Orchestration | orkiestracja | Many automated tasks joined in one workflow |
| Guardrails | bariery ochronne | Limits that keep automation safe |
| Desired state management **(new)** | zarządzanie stanem docelowym | Tool restores the approved configuration |
| Continuous integration and continuous deployment (CI/CD) | ciągła integracja i wdrażanie | Automated build, test and release |
| Agentic AI **(new)** | agentowa AI | AI that takes actions, not only answers |
| Predictive analysis **(new)** | analiza predykcyjna | Forecasts problems from past data |
| AI-augmented baseline **(new)** | wzorzec wspierany przez AI | AI learns normal behaviour and flags deviations |

### 4.7 Incident response

1. **Preparation** (przygotowanie): training, playbooks, tabletop exercises
2. **Identification** (identyfikacja): detection, advisories, threat hunting
3. **Investigation** (dochodzenie): forensics, preservation of evidence
4. **Containment** (powstrzymanie): isolate the system
5. **Negotiation** (negocjacje): deal with an extortionist, with legal advice
6. **Eradication and recovery** (usunięcie i odtworzenie): remove the cause, restore service
7. **Notification** (powiadomienie): stakeholders, customers, law enforcement; legal deadlines can start much earlier
8. **Post-incident** (działania poincydentalne): lessons learned, root cause

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Playbook | scenariusz reagowania | Response plan for one type of incident |
| Tabletop exercise | ćwiczenie sztabowe | Talking through an incident; nothing is touched |
| Simulation | symulacja | Practising with realistic actions |
| Threat hunting | polowanie na zagrożenia | Searching for attackers no alert has found |
| Chain of custody | łańcuch dowodowy | Record of who held the evidence and when |
| E-discovery | ujawnianie dowodów elektronicznych | Collecting electronic data for a legal case |
| Negotiation **(new)** | negocjacje | Dealing with an extortionist, with legal advice |
| Root cause analysis | analiza przyczyny źródłowej | Why it happened, not just what |
| Post-incident report (PIR) **(new)** | raport poincydentalny | Timeline, cause and improvements |

### 4.8 Investigation data

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Authentication log | dziennik uwierzytelniania | Logins, failures, lockouts |
| Metadata | metadane | Data about data: author, time, location |
| Internet Protocol Flow Information Export (IPFIX) **(new)** | eksport informacji o przepływach IP | Open standard based on NetFlow |
| Packet capture | przechwycony ruch | Proof of what was actually sent |
| Memory dump **(new)** | zrzut pamięci | Random access memory (RAM) contents; collect before power-off |
| Bit-level copy **(new)** | kopia bitowa | Exact disk copy, including deleted data |
| Snapshot **(new)** | migawka | State of a virtual machine at one moment |
| File integrity | integralność plików | Hash comparison shows changes |
| Order of volatility | kolejność ulotności | Collect the most short-lived evidence first |

### Week 6: supporting terms

| Obj. | Term | Po polsku | Meaning |
| --- | --- | --- | --- |
| 4.4 | Network management system (NMS) **(new)** | system zarządzania siecią | Central monitoring and control of network devices |
| 4.4 | Vulnerability scanner | skaner podatności | Tool that checks systems for known weaknesses |
| 4.4 | Log archiving | archiwizacja logów | Long-term storage of older logs |
| 4.4, 4.8 | Dashboard | pulpit monitorujący | Screen that sums up current security data |
| 4.4 | Security operations center (SOC) **(extra)** | centrum operacji bezpieczeństwa | Team that monitors and responds to threats |
| 4.4 | Dynamic Host Configuration Protocol (DHCP) **(extra)** | protokół dynamicznej konfiguracji hostów | Assigns IP addresses; its logs link an address to a device |
| 4.6 | Anomaly detection | wykrywanie anomalii | Finds behaviour that differs from normal |
| 4.6 | Ticket management | zarządzanie zgłoszeniami | Creates, routes and tracks requests automatically |
| 4.6 | Process engineering **(new)** | inżynieria procesów | Improving a process before automating it |
| 4.6 | Chatbot **(new)** | chatbot | AI assistant that answers in conversation |
| 4.6 | Security operations (SecOps) | operacje bezpieczeństwa | Security and IT operations working together |
| 4.6 | Security orchestration, automation, and response (SOAR) **(extra)** | orkiestracja, automatyzacja i reagowanie | Runs response workflows automatically across tools |
| 4.7 | Internal / external advisory **(new)** | komunikat wewnętrzny / zewnętrzny | Security warning from inside / outside the organisation |
| 4.7 | Digital forensics | informatyka śledcza | Collecting and analysing digital evidence |
| 4.7 | Evidence preservation | zabezpieczenie dowodów | Keeping evidence unchanged |
| 4.7 | Quarantine / isolation | kwarantanna / izolacja | Separating an infected system from others |
| 4.7 | Lessons learned | wnioski z incydentu | Review of what to improve next time |
| 4.8 | Log parsing | parsowanie logów | Extracting useful fields from raw logs |

## Week 7: Security Program Management and Oversight (14%)

### 5.1 Governance documents

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Policy | polityka | What must be done and why; mandatory |
| Standard | standard | Specific mandatory requirement: 14-character passwords |
| Procedure | procedura | Exact steps |
| Guideline | wytyczne | Recommendation; optional |
| Baseline | konfiguracja bazowa | Minimum secure configuration |
| Runbook **(new)** | instrukcja operacyjna | Technical steps for one operational task |
| Reference architecture **(new)** | architektura referencyjna | Approved design to copy |
| Acceptable use policy (AUP) | zasady dopuszczalnego użytkowania | What staff may do with company systems |
| Bring your own device (BYOD) policy **(new)** | polityka urządzeń prywatnych | Rules for personal devices at work |
| Clean desk policy **(new)** | polityka czystego biurka | No sensitive papers left out |
| Business continuity plan (BCP) | plan ciągłości działania | Keeps the business running |
| Disaster recovery plan (DRP) | plan odtwarzania po awarii | Restores IT systems |

### 5.2 Risk management

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Risk register | rejestr ryzyk | List of risks with owner, rating and treatment |
| Qualitative analysis | analiza jakościowa | High, medium, low |
| Quantitative analysis | analiza ilościowa | Money and percentages |
| Single loss expectancy (SLE) | oczekiwana strata jednostkowa | Cost of one event |
| Annualized rate of occurrence (ARO) | roczna częstość wystąpień | Events per year |
| Annualized loss expectancy (ALE) | oczekiwana strata roczna | SLE × ARO |
| Transfer | przeniesienie | Insurance or a contract |
| Accept | akceptacja | Live with it, with a sign-off |
| Avoid | unikanie | Stop the risky activity |
| Mitigate | ograniczanie | Add controls |
| Risk appetite | apetyt na ryzyko | How much risk the organisation is willing to take |
| Residual risk | ryzyko rezydualne | What is left after controls |
| Business impact analysis (BIA) | analiza wpływu na biznes | Finds critical processes; sets recovery time objective (RTO) and recovery point objective (RPO) |

### 5.3 Third-party risk

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Request for information (RFI) **(new)** | zapytanie o informacje | “What can you offer?” |
| Request for proposal (RFP) **(new)** | zaproszenie do składania ofert | “How would you solve this?” |
| Request for quote (RFQ) **(new)** | zapytanie o cenę | “What does exactly this cost?” |
| Expression of interest (EOI) **(new)** | wyrażenie zainteresowania | Vendor says it wants to take part |
| Due diligence | należyta staranność | Checking a vendor before signing |
| Service-level agreement (SLA) | umowa o poziomie usług | Promised service level, with penalties |
| Service-level objective (SLO) **(new)** | docelowy poziom usługi | The measurable target: 99.9% uptime |
| Memorandum of understanding (MOU) | protokół ustaleń | Statement of intent, usually not binding |
| Memorandum of agreement (MOA) | porozumienie o współpracy | More specific duties than an MOU |
| Non-disclosure agreement (NDA) | umowa o poufności | Keeps shared information secret |
| Master services agreement (MSA) | umowa ramowa | General terms for all later work |
| Statement of work (SOW) | zakres prac | Tasks, deliverables and dates of one project |
| Right to audit | prawo do audytu | You may inspect the vendor |
| Vendor lock-in **(new)** | uzależnienie od dostawcy | Leaving is too costly or hard |
| Rules of engagement | zasady prowadzenia testów | What a penetration tester may do, and when |

### 5.4 Compliance

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Attestation | poświadczenie | Formal statement that requirements are met |
| Acknowledgement | potwierdzenie zapoznania się | Employee signs that they read a policy |
| Sanctions | sankcje | Penalties from a regulator |
| Right to be forgotten | prawo do bycia zapomnianym | A person can ask for deletion of their data |
| Opt-in / opt-out **(new)** | zgoda / sprzeciw | Consent given first, or assumed until refused |
| Legal hold | zabezpieczenie danych na potrzeby sprawy | Do not delete: a case is pending |
| Anti-money laundering / counterterrorism financing (AML/CTF) **(new)** | przeciwdziałanie praniu pieniędzy i finansowaniu terroryzmu | Rules against hiding criminal money and funding terrorism; some industries must train staff |
| Data retention | retencja danych | How long data must be kept |

### 5.5 Audits and assessments

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Gap analysis | analiza luk | Current state compared with the required state |
| Audit charter **(new)** | karta audytu | Gives the audit its authority and scope |
| Internal / external audit | audyt wewnętrzny / zewnętrzny | Own staff, or an independent party |
| Known environment | znane środowisko | Tester has full information (white box) |
| Partially known environment | częściowo znane środowisko | Tester has some information (gray box) |
| Unknown environment | nieznane środowisko | Tester has no information (black box) |
| Passive reconnaissance | rekonesans pasywny | No contact with the target: public sources |
| Active reconnaissance | rekonesans aktywny | Touches the target: port scan |
| MITRE Adversarial Tactics, Techniques, and Common Knowledge (ATT&CK) **(new)** | MITRE ATT&CK | Catalogue of real attacker tactics and techniques |
| Cyber Kill Chain **(new)** | łańcuch ataku | Seven attack stages in order |
| Diamond Model **(new)** | model diamentowy | Adversary, capability, infrastructure, victim |

### 5.6 Security awareness

| Term | Po polsku | Meaning |
| --- | --- | --- |
| Onboarding training | szkolenie wstępne | Before access is granted |
| Targeted training **(new)** | szkolenie ukierunkowane | For one role, such as finance |
| Corrective training **(new)** | szkolenie naprawcze | After a mistake, such as a failed phishing test |
| Learning management system (LMS) **(new)** | platforma szkoleniowa | Delivers and tracks courses |
| Behavior risk scoring **(new)** | ocena ryzyka zachowań | Rates how risky a person’s behaviour is |
| Business email compromise (BEC) | przejęcie poczty firmowej | Fake or stolen business mailbox used to request payment |
| Situational awareness | świadomość sytuacyjna | Noticing what is unusual around you |

### Week 7: supporting terms

| Obj. | Term | Po polsku | Meaning |
| --- | --- | --- | --- |
| 5.1 | Request for comments (RFC) | dokument RFC | Published technical specification for the internet |
| 5.1 | Implementation guide | przewodnik wdrożenia | Advice on setting up a product or control |
| 5.1 | Vulnerability disclosure policy **(new)** | polityka ujawniania podatności | How outsiders report flaws and what happens next |
| 5.1 | Data disposal policy | polityka usuwania danych | Rules for destroying data safely |
| 5.2 | Exposure factor **(extra)** | współczynnik ekspozycji | Share of an asset’s value lost in one event; used to work out SLE |
| 5.3 | Conflict of interest | konflikt interesów | Personal or business ties that could bias a decision |
| 5.3 | Vendor registry **(new)** | rejestr dostawców | List of vendors with their risk and status |
| 5.3 | Vendor assessment | ocena dostawcy | Reviewing a vendor’s security |
| 5.3 | Return on investment (ROI) | zwrot z inwestycji | Benefit gained compared with cost |
| 5.3 | Jurisdiction | jurysdykcja | Which country’s law applies |
| 5.3 | Assurance mechanisms | mechanizmy zapewnienia | Evidence that a vendor meets its obligations |
| 5.4 | Anti-bribery **(new)** | przeciwdziałanie korupcji | Rules against giving or taking bribes |
| 5.4 | Data correction **(new)** | sprostowanie danych | A person can have wrong data fixed |
| 5.4 | Processing restriction / prevention **(new)** | ograniczenie / wstrzymanie przetwarzania | Limiting / stopping the use of someone’s data |
| 5.4 | Legal order **(new)** | nakaz prawny | Binding demand from a court or authority |
| 5.5 | Sampling | próbkowanie | Checking a selection instead of everything |
| 5.5 | Assertion | oświadczenie kierownictwa | Management’s claim that the audit tests |
| 5.5 | Self-assessment | samoocena | The organisation checks itself |
| 5.5 | Audit committee | komitet audytu | Board-level group that oversees audits |
| 5.5 | Regulatory examination | kontrola regulacyjna | Formal inspection by an authority |
| 5.5 | Offensive / defensive / integrated testing | testy ofensywne / defensywne / zintegrowane | Attack / detect and respond / both sides work together |
| 5.5 | Functional / behavioral testing **(new)** | testy funkcjonalne / behawioralne | Does the control work / how do people or systems act |
| 5.6 | Social engineering | socjotechnika | Manipulating people into unsafe actions |
| 5.6 | Removable media | nośniki wymienne | USB drives and similar; can carry malware |
| 5.6 | Operational security | bezpieczeństwo operacyjne | Not revealing details useful to attackers |

## Week 8: Review sheet

### Pairs that are easy to confuse

| Pair | The difference |
| --- | --- |
| Authentication / authorization | Who you are / what you may do |
| Hashing / encryption | One-way / reversible with a key |
| Encrypt / sign | Recipient’s public key / sender’s private key |
| Tokenization / masking | Original can be looked up / part of the value is hidden |
| Common Vulnerabilities and Exposures (CVE) / Common Vulnerability Scoring System (CVSS) | Which flaw / how severe |
| CVSS / Exploit Prediction Scoring System (EPSS) / Known Exploited Vulnerabilities (KEV) | How severe / how likely to be exploited soon / already being exploited |
| Virus / worm | Needs a user / spreads alone |
| Password spraying / brute force | Many accounts / one account |
| Prompt injection / jailbreaking | Overrides the application’s instructions / breaks the model’s safety rules |
| Poisoning / evasion | Attacks training / attacks the finished model |
| Intrusion detection system (IDS) / intrusion prevention system (IPS) | Alerts / blocks |
| Sender Policy Framework (SPF) / DomainKeys Identified Mail (DKIM) / Domain-based Message Authentication, Reporting, and Conformance (DMARC) | Allowed servers / signature / what to do on failure |
| Security Assertion Markup Language (SAML) / Open Authorization (OAuth) | Authentication for single sign-on (SSO) / delegated authorization |
| Mandatory access control (MAC) / discretionary access control (DAC) | System labels decide / owner decides |
| Recovery time objective (RTO) / recovery point objective (RPO) | Time offline / data lost |
| Playbook / runbook | Response to an incident type / steps for a technical task |
| Policy / standard / guideline | Must, in general / must, in detail / should |
| Service-level agreement (SLA) / service-level objective (SLO) | Contract / the target inside it |
| Master services agreement (MSA) / statement of work (SOW) | General terms / one project |
| Controller / processor | Decides / acts on instructions |

### Formulas

- **Single loss expectancy (SLE) = asset value × exposure factor.** A 100,000 zł server that loses 40% of its value: SLE = 40,000 zł.
- **Annualized loss expectancy (ALE) = SLE × annualized rate of occurrence (ARO).** If it happens once every two years, ARO = 0.5 and ALE = 20,000 zł.
- **Is a control worth it?** Yes, if it lowers ALE by more than it costs per year.
- **Availability = mean time between failures (MTBF) ÷ (MTBF + mean time to repair (MTTR)).**

### Ports worth knowing

The objectives do not list port numbers, but firewall and log questions are easier if you know these.

| Service | Port | Secure version |
| --- | --- | --- |
| File Transfer Protocol (FTP) | 21 | Secure Shell (SSH) File Transfer Protocol (SFTP) 22, FTP Secure (FTPS) 990 |
| Secure Shell (SSH) | 22 |  |
| Telnet | 23 | Use SSH 22 |
| Simple Mail Transfer Protocol (SMTP) | 25 | 465 with Transport Layer Security (TLS); 587 with STARTTLS, a command that switches the connection to TLS |
| Domain Name System (DNS) | 53 | DNS over TLS 853 |
| Hypertext Transfer Protocol (HTTP) | 80 | HTTP Secure (HTTPS) 443 |
| Kerberos | 88 |  |
| Post Office Protocol version 3 (POP3) | 110 | 995 |
| Internet Message Access Protocol (IMAP) | 143 | 993 |
| Simple Network Management Protocol (SNMP) | 161, 162 | Same ports, version 3 |
| Lightweight Directory Access Protocol (LDAP) | 389 | LDAP Secure (LDAPS) 636 |
| Server Message Block (SMB) | 445 |  |
| Syslog | 514 | 6514 with TLS |
| Remote Authentication Dial-In User Service (RADIUS) | 1812, 1813 |  |
| Remote Desktop Protocol (RDP) | 3389 |  |

## Sources and limits

The dictionary was first built from CompTIA’s draft objectives v1.4, then checked against the final version 2.0, which is now at the link below.

- [CompTIA SY0-801 objectives, final v2.0](https://lecbyo.files.cmp.optimizely.com/download/77f3bd3223ac11f180820e495f189928): objectives and terms
- [Training Camp SY0-801 quick reference](https://trainingcamp.com/wp-content/uploads/2026/11/TC-SecurityPlus-801-Quick-Reference.pdf): based on final objectives v2.0; source of the weights and the **(new)** marks

The definitions are written for this dictionary, not copied from CompTIA. The Polish terms are working translations; where Polish IT staff normally use the English word, learn the English one. Some entries are additions that no objective names: those marked (extra), plus EPSS, KEV, VM escape, order of volatility and the port numbers.
