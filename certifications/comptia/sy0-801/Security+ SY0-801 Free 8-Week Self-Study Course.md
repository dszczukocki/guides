# Security+ SY0-801: Free 8-Week Self-Study Course

1 Dec 2026 · @Den

## At a glance

This course covers every SY0-801 objective in 8 weeks, about 80 hours in total, using only free material. It costs 0 zł; you pay only for the exam voucher, which Securitum's BASIC tier doesn't include either.

|  | This course | Securitum BASIC ([page](https://sklep.securitum.pl/comptia-security-plus-pazdziernik-2026/mikolaj50)) |
| --- | --- | --- |
| Cost | 0 zł | 2,459.39 zł gross |
| Exam voucher | Not included | Not included (PLUS tier and up) |
| Exam version | SY0-801 | SY0-801 |
| Length | 8 weeks, \~10 h/week, \~80 h | 7 weeks, 54 h live |
| Format | Self-paced: video, flashcards, labs, quizzes | 16 live sessions + recordings |
| Hands-on | 16 labs on free platforms and your own VM lab | Course labs (9 weeks + 100 days of access) |
| Exam practice | Weekly domain quizzes, PBQ drills, 2 full mocks | Practice tests, a mid-course mock, final simulations |
| Language | English, the same as the exam | Polish |
| Help | Messer's monthly live Q&A, Discord, r/CompTIA | Securitum trainers, Discord |

Where it beats the paid course:

- **Objective-driven:** each week ticks off a set of the official exam objectives, so nothing on the exam goes uncovered.
- **Built for recall:** you make flashcards and take a quiz every week, so you practise remembering things, not just watching.
- **More practice:** there's a lab for every topic area, and the PBQ (performance-based question) drills copy the exam's hardest question type.

Where it falls short: there's no live trainer to ask, nothing in Polish, and nobody holds you to a schedule. The weekly checkpoints in the syllabus are meant to make up for that.

## Week 0: setup (about 4 hours)

Before week 1, set up your checklist, your accounts and a home lab. Every later week assumes these are ready.

- [ ] Download the SY0-801 exam objectives

  CompTIA's objectives list 27 objectives across 5 domains ([draft v1.4 PDF](https://lecbyo.files.cmp.optimizely.com/download/77f3bd3223ac11f180820e495f189928)). Check CompTIA's [Security+ V8 page](https://www.comptia.org/en-us/certifications/security/v8/) for the final version. Turn each objective into a line in your notes so you can rate it red, amber or green.
- [ ] Install Anki

  It's free on desktop and Android. You'll add 20 to 40 flashcards a week and review them every day, which takes about 15 minutes.
- [ ] Build the home lab

  Install VirtualBox, then a Kali Linux VM and a Metasploitable 2 VM, both on a host-only network so the vulnerable machine never touches your real network. A computer with 16 GB of RAM can run them side by side; with 8 GB, run one at a time.
- [ ] Install the free tools

  Wireshark, Burp Suite Community Edition and the AWS CLI.
- [ ] Create the free accounts

  [TryHackMe](https://tryhackme.com/free-rooms), [PortSwigger Web Security Academy](https://portswigger.net/web-security), [CyberDefenders](https://cyberdefenders.org/blue-team-labs) and an AWS Free Tier account (you need one for flAWS levels 2 and up).
- [ ] Join the study community

  Sign up for [Professor Messer's Security+ pop quizzes](https://www.professormesser.com/join-my-pop-quiz-mailing-lists/#secplus) and join his [Discord](https://www.professormesser.com/discord).
- [ ] Pick a target exam week

  Aim for week 9 or 10, and book the exam only after you pass the week 7 mock (see Final stretch).

## Weekly rhythm (about 10 hours)

Each week follows the same loop: learn, recall, practise, test, fix. The fixed loop does the job a live class's timetable would.

| When | What you do | Time |
| --- | --- | --- |
| Every day | Anki review | 15 min (about 1.75 h a week) |
| Days 1–2 | Watch Messer's videos for the week's objectives at 1.25×. Write a half page per objective in your own words and turn anything you'd forget into cards. | 4 h |
| Days 3–4 | Do the week's two labs and write up each one (template below) | 3 h |
| Day 5 | Quiz: 30 scenario questions on the week's objectives | 1 h |
| Day 6 | Checkpoint: rate each objective red, amber or green, and re-study the reds | 1 h |

Lab write-up, 4 lines (this is what makes labs pay off in "given a scenario" questions):

1. What I did and what I found
2. Which exam objective it belongs to
3. What a real attacker would gain
4. Which control would have stopped it, and the control type (preventive, detective, corrective and so on)

Rules that keep it honest:

- **Write cards as scenarios, not definitions.** "A user gets a text asking for an MFA code" beats "Define smishing".
- **A red objective can't carry over twice.** If it's still red after a week, it gets the first hour of the next week.
- **Free question banks are thin.** Fill the gap by explaining each objective out loud in 60 seconds, or ask an AI assistant to write scenario questions from that week's objective list.

## Syllabus

The weeks follow exam weight: the two biggest domains, Threats (24%) and Security Operations (27%), get two weeks each. Every one of the 27 objectives falls in a named week, and there are 16 labs in total.

| Week | Domain (exam weight) | Objectives | Labs |
| --- | --- | --- | --- |
| 1 | 1.0 General Security Concepts (16%) | 1.1 Concepts and controls · 1.2 Change management · 1.3 Cryptography | **Lab 1, OpenSSL:** hash a file with SHA-256, encrypt and decrypt it with AES, make an RSA key pair, sign and verify a file, create a CSR and a self-signed certificate, and inspect a real site's certificate chain with `openssl s_client`. **Lab 2, Change request:** write one for patching a production server, with impact analysis, a maintenance window, a backout plan and approvers. |
| 2 | 2.0 Threats, Vulnerabilities, and Attacks (24%), part 1 | 2.1 Threats and vulnerabilities · 2.2 Threat actors · 2.3 Threat vectors · 2.4 Vulnerability types and attack surfaces | **Lab 3, [PortSwigger](https://portswigger.net/web-security/all-labs) Apprentice labs:** 2 SQL injection, 2 XSS (reflected and stored) and 1 path traversal. **Lab 4, Attack surface:** run `nmap -sV` from Kali against Metasploitable, look up CVEs for 3 of the services, then exploit the vsftpd 2.3.4 backdoor with Metasploit. |
| 3 | 2.0 Threats, part 2 | 2.5 Indicators of malicious activity · 2.6 AI threats | **Lab 5, Network indicators:** solve a free network forensics lab on [CyberDefenders](https://cyberdefenders.org/blue-team-labs) in Wireshark. **Lab 6, Log indicators:** brute-force SSH on your lab VM with Hydra, then find the evidence by hand in `auth.log`. **Lab 7, AI attacks:** [Gandalf](https://gandalf.lakera.ai) levels 1–7, then PortSwigger's 4 [Web LLM attack](https://portswigger.net/web-security/llm-attacks) labs. Read the [OWASP Top 10 for LLM Applications](https://owasp.org/www-project-top-10-for-large-language-model-applications/) alongside. |
| 4 | 3.0 Security Architecture (19%) | 3.1 Architecture models · 3.2 Securing infrastructure · 3.3 Data protection · 3.4 Resilience and recovery | **Lab 8, Cloud misconfiguration:** [flAWS](http://flaws.cloud) levels 1–6, covering open S3 buckets, keys leaked in git, public snapshots and the metadata service. **Lab 9, Firewall rules:** write `ufw` or `iptables` rules on a Linux VM that allow SSH only from Kali, prove it with `nmap`, then draw your lab network with its security zones. |
| 5 | 4.0 Security Operations (27%), part 1 | 4.1 Mitigating controls · 4.2 Asset management · 4.3 Vulnerability management · 4.5 Identity and access management | **Lab 10, Vulnerability scan:** scan Metasploitable with Greenbone OpenVAS or Nessus Essentials, rank the top 5 findings by CVSS and exploitability, fix one and rescan. **Lab 11, AWS IAM:** create a user that can only read one S3 bucket, require MFA, then check that every other action is denied. |
| 6 | 4.0 Security Operations, part 2 | 4.4 Alerting and monitoring · 4.6 Automation and orchestration · 4.7 Incident response · 4.8 Investigation data sources | **Lab 12, Wazuh SIEM:** import the [Wazuh OVA](https://documentation.wazuh.com/current/deployment-options/virtual-machine/virtual-machine.html), add an agent, repeat the Hydra attack and watch the alert fire. Then turn on active response so the attacker's IP is blocked automatically. **Lab 13, Investigation:** solve a free CyberDefenders endpoint or log lab and write a timeline using the NIST incident response phases. |
| 7 | 5.0 Security Program Management and Oversight (14%) | 5.1 GRC artifacts · 5.2 Risk management · 5.3 Third-party risk · 5.4 Compliance · 5.5 Audits and assessments · 5.6 Security awareness | **Lab 14, Risk register:** list 5 risks for a fictional company, work out SLE, ARO and ALE for each, choose a treatment, and set RTO and RPO for 2 systems. **Lab 15, Mini security program:** write a one-page acceptable use policy, a vendor questionnaire for one supplier and a 4-week phishing-awareness plan with metrics. **Mock exam 1** at the end of the week. |
| 8 | Review, all domains | Every objective still red or amber | **Lab 16, Capstone:** attack Metasploitable from Kali while Wazuh watches, then write a full incident report (detection, containment, eradication, recovery, lessons learned) that names an objective for each finding. **PBQ drills** and **Mock exam 2** (see Final stretch). |

Only attack machines you own or platforms that invite it. Labs 4, 6, 10, 12 and 16 run against your own VMs.

## Final stretch: mocks, PBQs and booking

Book the exam only after Mock 1 shows you're ready; it's the one firm gate in the course. The real exam has a maximum of 90 questions in 90 minutes, and you pass at 750 on a 100–900 scale ([CompTIA](https://www.comptia.org/en-us/certifications/security/v8/)).

**Mock exams (free)**

1. **Mock 1, end of week 7:** the [Mastery Exam Prep](https://masteryexamprep-com.pages.dev/exams/comptia/sy0-801/) free 90-question SY0-801 diagnostic, timed at 90 minutes.
2. **Mock 2, week 8:** [Training Camp's free 50-question SY0-801 test](https://trainingcamp.com/security-plus-practice-test/) (it asks for your name and phone number) plus the [FlashGenius](https://flashgenius.net/sample-tests/comptia-security/sy0-801/quick-start) and [CertCrush](https://www.certcrush.app/courses/comptia-security-sy0-801/sample) free samples, about 85 questions in all. Take them in one 90-minute sitting.

After each mock, sort every wrong answer by objective. Those objectives go back to red.

**PBQ drills (week 8)**

- Do the 3 free PBQs on [Dion Training's SY0-801 downloads page](https://www.diontraining.com/pages/security-801-downloadable-resources).
- Turn your lab write-ups into 5 PBQ-style tasks and time yourself: write a firewall rule set (Lab 9), match attacks to their indicators (Labs 5–6), put controls onto your lab network diagram, order the incident response steps (Lab 13) and work out ALE (Lab 14).

**Readiness gate.** These thresholds are a common rule of thumb, not a CompTIA number:

- [ ] Mock 1 at 80% or higher
- [ ] No objective still red, and no more than 5 amber
- [ ] Each PBQ drill done in about 6 minutes or less

All three met: book the exam with Pearson VUE (online or at a test centre) for week 9 or 10. Mock 1 under 75%: spend week 8 on your two weakest domains and move the exam back a week.

**On exam day:** flag the PBQs, answer every multiple-choice question first, then go back. If a warning says that you cannot return to a PBQ, do it when it appears. That way a slow PBQ can't eat the time you need for 20 easy questions.

## Resources

Everything the course uses is listed here, in the order you first need it.

| Resource | What it's for | Weeks | Cost |
| --- | --- | --- | --- |
| [CompTIA SY0-801 objectives](https://lecbyo.files.cmp.optimizely.com/download/77f3bd3223ac11f180820e495f189928) | Master checklist of the 27 objectives | 0–8 | Free |
| [Professor Messer SY0-801 course](https://www.professormesser.com/sy0-801-certification-course/sy0-801-security-plus-course/) | Main video teaching for every objective | 1–8 | Free |
| [Messer pop quizzes](https://www.professormesser.com/join-my-pop-quiz-mailing-lists/#secplus) and [Discord](https://www.professormesser.com/discord) | Daily questions and a place to ask | 1–8 | Free |
| Anki | Spaced-repetition flashcards | 0–8 | Free (desktop, Android) |
| VirtualBox, Kali Linux, Metasploitable 2 | Home lab; Kali includes nmap, Metasploit and Hydra | 2–8 | Free |
| Wireshark, Burp Suite Community, AWS CLI | Packet analysis, web testing, AWS labs | 2–5 | Free |
| [PortSwigger Web Security Academy](https://portswigger.net/web-security) | Web and LLM attack labs | 2–3 | Free |
| [Gandalf](https://gandalf.lakera.ai) | Prompt-injection game | 3 | Free |
| [OWASP Top 10 for LLM Applications](https://owasp.org/www-project-top-10-for-large-language-model-applications/) | Reading for objective 2.6 | 3 | Free |
| [CyberDefenders](https://cyberdefenders.org/blue-team-labs) | Forensics and investigation labs | 3, 6 | Free labs; some are premium |
| [flAWS](http://flaws.cloud) | AWS misconfiguration challenge | 4 | Free; levels 2+ need an AWS account |
| AWS Free Tier | IAM lab, flAWS | 4–5 | Free tier |
| Greenbone OpenVAS or Nessus Essentials | Vulnerability scanning | 5 | Free |
| [Wazuh OVA](https://documentation.wazuh.com/current/deployment-options/virtual-machine/virtual-machine.html) | SIEM, alerting, active response | 6, 8 | Free; needs 4 cores, 8 GB RAM, 50 GB disk |
| [TryHackMe free rooms](https://tryhackme.com/free-rooms) | Extra practice for any red objective | Any | Free (650+ rooms) |
| [Dion Training SY0-801 downloads](https://www.diontraining.com/pages/security-801-downloadable-resources) | Study guide, study plan, 3 PBQs | 0, 8 | Free |
| Mastery Exam Prep, Training Camp, FlashGenius, CertCrush | Mock exams (links in Final stretch) | 7–8 | Free |

The Wazuh appliance runs only on 64-bit Intel or AMD computers ([Wazuh docs](https://documentation.wazuh.com/current/installation-guide/virtual-machine.html)). On an Apple Silicon Mac, use TryHackMe's browser-based machines for the VM labs instead.

## Gaps, and what's worth paying for

The one thing worth buying is a full practice-exam set. Everything else you can do without.

| Gap | How the course covers it | Paid fix, if you want one |
| --- | --- | --- |
| Too few practice questions | Weekly scenario quizzes, free mocks, PBQ drills from your labs | One Udemy practice-exam set for SY0-801, bought on sale |
| No live trainer | Messer's monthly live Q&A and his Discord | Securitum's ULTIMATE tier includes a 1:1 session |
| Nobody holds you to a schedule | Weekly checkpoint and the Mock 1 gate | A study partner from Discord costs nothing |
| Not in Polish | The exam is in English, so studying in English trains the exam's wording | None needed |
| Exam voucher | Not included in either course | Check the CompTIA store and Messer's discounted vouchers page |

**If you'd rather take SY0-701:** it stays available in English until 11 June 2027 ([Decryption Digest](https://www.decryptiondigest.com/blog/comptia-security-plus-sy0-801-vs-sy0-701-what-changed), citing CompTIA). Free 701 material is more mature, and the same plan works with Messer's SY0-701 course. Swap in the 701 objectives and drop objective 2.6 (AI).

### Sources

- [Securitum CompTIA Security+ course page](https://sklep.securitum.pl/comptia-security-plus-pazdziernik-2026/mikolaj50)
- [CompTIA Security+ V8 page](https://www.comptia.org/en-us/certifications/security/v8/)
- [CompTIA SY0-801 exam objectives, draft v1.4](https://lecbyo.files.cmp.optimizely.com/download/77f3bd3223ac11f180820e495f189928)
- [Decryption Digest: SY0-801 vs SY0-701](https://www.decryptiondigest.com/blog/comptia-security-plus-sy0-801-vs-sy0-701-what-changed)
- [Professor Messer SY0-801 page](https://www.professormesser.com/sy0-801-certification-course/)
- [Wazuh VM requirements](https://documentation.wazuh.com/current/installation-guide/virtual-machine.html)
