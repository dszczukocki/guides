# Wazuh Administration Guide

This guide is for system administrators who install and operate Wazuh. It uses a style based on ASD-STE100 Simplified Technical English. For the technical terms, see [Technical terms](#technical-terms).

**Scope.** This guide applies to Wazuh 4.x, version 4.8 and later, on Linux servers. Some procedures changed in 4.8, for example vulnerability detection. For Wazuh 5.x, read the official upgrade notes before you use this guide.

**Conventions.**

- Run all commands as `root`. If a step tells you a different user, use that user.
- Text in angle brackets is a placeholder. Replace it with your value, for example `<MANAGER_IP>`.
- `4.X` (uppercase X) is a placeholder for the minor version of Wazuh, for example `4.12`. Use the same version on all components.
- `4.x` (lowercase x) is literal text, for example in package repository URLs and index names. Do not replace it.
- `<VERSION>` is the full package version, for example `4.12.0`.
- Paths start at `/var/ossec/` on the Wazuh server and on Linux agents.
- Commands for Debian and Ubuntu use `apt-get`. Commands for RHEL-type systems use `dnf`. Use the command for your system.
- The examples show only the important lines of a file.

**Safety notices.**

- **CAUTION** identifies a risk of data loss, service loss, or a security exposure.
- **NOTE** gives information that helps you do the task.

Test each procedure in a test environment before you use it in production.

---

## Contents

1. [Architecture](#1-architecture)
2. [Plan the installation](#2-plan-the-installation)
3. [Install Wazuh](#3-install-wazuh)
4. [Secure the installation](#4-secure-the-installation)
5. [Enroll agents](#5-enroll-agents)
6. [Agent groups and central configuration](#6-agent-groups-and-central-configuration)
7. [Manager configuration](#7-manager-configuration)
8. [Log collection](#8-log-collection)
9. [File integrity monitoring](#9-file-integrity-monitoring)
10. [Configuration assessment and vulnerability detection](#10-configuration-assessment-and-vulnerability-detection)
11. [Custom decoders and rules](#11-custom-decoders-and-rules)
12. [Active response](#12-active-response)
13. [Notifications and integrations](#13-notifications-and-integrations)
14. [Indexer data management](#14-indexer-data-management)
15. [Health checks](#15-health-checks)
16. [Backup and restore](#16-backup-and-restore)
17. [Upgrade Wazuh](#17-upgrade-wazuh)
18. [Find and repair problems](#18-find-and-repair-problems)
19. [Routine tasks](#19-routine-tasks)
20. [File and command reference](#20-file-and-command-reference)
- [Technical terms](#technical-terms)

---

## 1. Architecture

Wazuh has four main components:

| Component | Function | Main service |
|---|---|---|
| Agent | Collects events on an endpoint. Sends the events to the server. Runs active responses. | `wazuh-agent` |
| Server (manager) | Receives events. Decodes events and applies rules. Writes alerts. Contains the API. | `wazuh-manager` |
| Indexer | Stores alerts and inventory data. Gives search functions. Based on OpenSearch. | `wazuh-indexer` |
| Dashboard | Web interface for alerts, agents, and configuration. Based on OpenSearch Dashboards. | `wazuh-dashboard` |

Filebeat operates on each server node. It sends alerts from the server to the indexer.

The data flow is:

```text
agent --(1514/tcp)--> server --> alerts.json --> Filebeat --(9200/tcp)--> indexer <--(9200/tcp)-- dashboard <--(443/tcp)-- browser
                         ^                                                                          |
                         +-------------------------------(55000/tcp API)----------------------------+
```

### 1.1 Network ports

Open only the ports that are necessary. Limit each port to the hosts in the "From" column.

| Port | Protocol | From | To | Function |
|---|---|---|---|---|
| 1514 | TCP | Agents | Server | Agent events and commands |
| 1515 | TCP | Agents | Server (master recommended) | Agent enrollment |
| 1516 | TCP | Server nodes | Server (master) | Server cluster |
| 514 | UDP or TCP | Network devices | Server | Syslog input (optional) |
| 55000 | TCP | Dashboard, admin hosts | Server | Wazuh API |
| 9200 | TCP | Server (Filebeat and manager), dashboard, admin hosts | Indexer | Indexer REST API |
| 9300–9400 | TCP | Indexer nodes | Indexer nodes | Indexer cluster |
| 443 | TCP | Users | Dashboard | Web interface |

### 1.2 Deployment types

- **All-in-one.** One host has the indexer, the server, and the dashboard. Use it for tests and for small sites.
- **Distributed.** Each component is on different hosts. Use it for production with more than approximately 100 agents, or when high availability is necessary.

---

## 2. Plan the installation

### 2.1 Hardware

Use these values first for an all-in-one host with 90 days of alerts. Monitor the real use. Then adjust the values.

| Agents | vCPU | RAM | Disk |
|---|---|---|---|
| 1–25 | 4 | 8 GB | 50 GB |
| 26–50 | 8 | 8 GB | 100 GB |
| 51–100 | 8 | 8 GB | 200 GB |

The disk use depends on the event rate, not only on the number of agents. A web server with a high log volume can make more data than 50 workstations.

For a distributed deployment, read the hardware tables in the official documentation for each component.

### 2.2 Operating system

**CAUTION:** Do not run other services that use much memory on the indexer hosts. The indexer uses half of the RAM for the Java heap. It uses the other RAM for the file cache.

1. Use a 64-bit Linux distribution that Wazuh can operate on, for example Ubuntu LTS, Debian, RHEL, Rocky Linux, or Amazon Linux.
2. Set the hostname. Do not change the hostname after the installation.
3. Synchronize the clock with NTP on all hosts. Alerts and certificates use the time.
4. Make sure that each host can find the IP addresses of the other hosts from their names. Or use IP addresses.
5. On indexer hosts, set the virtual memory limit:

   ```bash
   sysctl -w vm.max_map_count=262144
   echo 'vm.max_map_count=262144' > /etc/sysctl.d/99-wazuh-indexer.conf
   ```

6. Put `/var/lib/wazuh-indexer` on a separate disk or volume. Then a full indexer disk cannot fill the system disk.

---

## 3. Install Wazuh

Use the assisted installation script `wazuh-install.sh`. The script installs the packages, makes the certificates, and sets the passwords.

**NOTE:** The dashboard has a wizard that makes the agent installation commands. The wizard is in **Agents management > Summary > Deploy new agent**.

### 3.1 All-in-one installation

1. Download the script:

   ```bash
   curl -sO https://packages.wazuh.com/4.X/wazuh-install.sh
   ```

2. Run the script:

   ```bash
   bash wazuh-install.sh -a
   ```

3. Record the `admin` password from the output. The script also writes all passwords to `wazuh-install-files.tar`.
4. To show all passwords:

   ```bash
   tar -axf wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt -O
   ```

5. Open `https://<HOST_IP>` in a browser. Log in as `admin`.
6. Do the steps in [Secure the installation](#4-secure-the-installation).

### 3.2 Distributed installation

Do the steps in this sequence: certificates, indexer, server, dashboard.

#### 3.2.1 Make the configuration files and certificates

1. On one host, download the script and the configuration template:

   ```bash
   curl -sO https://packages.wazuh.com/4.X/wazuh-install.sh
   curl -sO https://packages.wazuh.com/4.X/config.yml
   ```

2. Edit `config.yml`. Add one entry for each node:

   ```yaml
   nodes:
     indexer:
       - name: indexer-1
         ip: "<INDEXER_1_IP>"
       - name: indexer-2
         ip: "<INDEXER_2_IP>"
       - name: indexer-3
         ip: "<INDEXER_3_IP>"
     server:
       - name: server-1
         ip: "<SERVER_1_IP>"
         node_type: master
       - name: server-2
         ip: "<SERVER_2_IP>"
         node_type: worker
     dashboard:
       - name: dashboard
         ip: "<DASHBOARD_IP>"
   ```

3. Make the files:

   ```bash
   bash wazuh-install.sh --generate-config-files
   ```

   **CAUTION:** Keep `wazuh-install-files.tar` in a secure location. It contains the root CA key and all passwords. Section [Protect the certificates](#42-protect-the-certificates) tells you when to remove it from the nodes.

4. Copy `wazuh-install-files.tar` and `wazuh-install.sh` to all nodes. Use a secure method, for example `scp`. Put both files in the same directory on each node.

#### 3.2.2 Install the indexer nodes

1. On each indexer node, run the script with the node name from `config.yml`:

   ```bash
   bash wazuh-install.sh --wazuh-indexer indexer-1
   ```

2. After you install all indexer nodes, run this command one time on one indexer node:

   ```bash
   bash wazuh-install.sh --start-cluster
   ```

3. Get the `admin` password:

   ```bash
   tar -axf wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt -O | grep -P "'admin'" -A 1
   ```

4. Make sure that the cluster is healthy:

   ```bash
   curl --cacert /etc/wazuh-indexer/certs/root-ca.pem -u admin "https://<INDEXER_1_IP>:9200/_cat/nodes?v"
   ```

   The output must show all indexer nodes.

#### 3.2.3 Install the server nodes

1. Install the master node first:

   ```bash
   bash wazuh-install.sh --wazuh-server server-1
   ```

2. Install each worker node:

   ```bash
   bash wazuh-install.sh --wazuh-server server-2
   ```

3. On the master node, make sure that all nodes are connected:

   ```bash
   /var/ossec/bin/cluster_control -l
   ```

#### 3.2.4 Install the dashboard

1. On the dashboard node, run:

   ```bash
   bash wazuh-install.sh --wazuh-dashboard dashboard
   ```

2. Open `https://<DASHBOARD_IP>`. Log in as `admin`.

### 3.3 Stop automatic upgrades

A package upgrade that you did not plan can make the components incompatible. After the installation, deactivate the Wazuh package repository on all servers.

Debian and Ubuntu:

```bash
sed -i "s/^deb /#deb /" /etc/apt/sources.list.d/wazuh.list
apt-get update
```

RHEL-type systems:

```bash
sed -i "s/^enabled=1/enabled=0/" /etc/yum.repos.d/wazuh.repo
```

Activate the package repository again only when you do a planned upgrade.

To activate the package repository on Debian and Ubuntu:

```bash
sed -i "s/^#deb /deb /" /etc/apt/sources.list.d/wazuh.list
apt-get update
```

To activate the package repository on RHEL-type systems:

```bash
sed -i "s/^enabled=0/enabled=1/" /etc/yum.repos.d/wazuh.repo
```

---

## 4. Secure the installation

Do these steps immediately after the installation.

### 4.1 Change the passwords

The installer makes random passwords. Change them if other persons saw the installer output, or if your policy tells you to change them.

Password rules: 8 to 64 characters. Use at least one uppercase letter, one lowercase letter, one number, and one symbol from `.*+?-`.

**CAUTION:** Do not leave passwords in the shell history. Do these steps only on hosts where untrusted users cannot log in. Other users can see a password in the process list while the command runs.

Before you start, prepare the shell:

1. Run `export HISTCONTROL=ignorespace`.
2. Start each command that contains a password with a space. The examples in this guide show this space.

The password tool is on the indexer nodes in `/usr/share/wazuh-indexer/plugins/opensearch-security/tools/wazuh-passwords-tool.sh`. To get it on other nodes, download it:

```bash
curl -sO https://packages.wazuh.com/4.X/wazuh-passwords-tool.sh
```

**All-in-one:**

1. Change the passwords of all indexer users and all API users (`wazuh` and `wazuh-wui`) with one command:

   ```bash
    bash /usr/share/wazuh-indexer/plugins/opensearch-security/tools/wazuh-passwords-tool.sh --api --change-all --admin-user wazuh --admin-password '<CURRENT_WAZUH_API_PASSWORD>'
   ```

2. Record the new passwords from the output in your password manager.
3. Make sure that the output shows new passwords for the indexer users and for the API users. If the output shows only the API users, run the tool again with only `--change-all`. Then record the new output.
4. Set the new `admin` password in the Wazuh keystore. Do step 3 of the distributed procedure.
5. Make sure that `/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml` contains the new `wazuh-wui` password. If it does not, do steps 6 and 7 of the distributed procedure.
6. Log in to the dashboard. Make sure that the dashboard shows the agents. This shows that the API connection operates.

**Distributed:**

1. On one indexer node, change the password of one indexer user. For example, for the `admin` user:

   ```bash
    bash /usr/share/wazuh-indexer/plugins/opensearch-security/tools/wazuh-passwords-tool.sh -u admin -p '<NEW_PASSWORD>'
   ```

   For the `kibanaserver` user, use `-u kibanaserver`.

2. If you changed the `admin` password, update the Filebeat keystore on each server node:

   ```bash
    echo '<NEW_PASSWORD>' | filebeat keystore add password --stdin --force
   systemctl restart filebeat
   ```

3. The manager uses an indexer user. By default, this user is `admin`. If you changed its password, update the Wazuh keystore on each server node:

   ```bash
    echo '<NEW_PASSWORD>' | /var/ossec/bin/wazuh-keystore -f indexer -k password
   systemctl restart wazuh-manager
   ```

   If you do not do this step, vulnerability detection stops. The dashboard does not show an error.

4. If you changed the `kibanaserver` password, update the dashboard keystore on the dashboard node:

   ```bash
    echo '<NEW_PASSWORD>' | /usr/share/wazuh-dashboard/bin/opensearch-dashboards-keystore --allow-root add -f --stdin opensearch.password
   systemctl restart wazuh-dashboard
   ```

5. To change the API passwords (`wazuh` and `wazuh-wui`), download the tool to the master server node. Then run it:

   ```bash
    bash wazuh-passwords-tool.sh --api --change-all --admin-user wazuh --admin-password '<CURRENT_WAZUH_API_PASSWORD>'
   ```

6. If you changed the `wazuh-wui` password, update `/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml` on the dashboard node.
7. Restart the dashboard.

### 4.2 Protect the certificates

**CAUTION:** Keep a copy of the root CA key (`root-ca.key`) offline before you remove the archives. Without this key, you cannot make new node certificates. Then you must replace all certificates.

1. Store a copy of `wazuh-install-files.tar` in a secure location. If you made `wazuh-certificates.tar` with `wazuh-certs-tool.sh`, store it also.
2. Remove these archives from all nodes.
3. Make sure that only `root` and the service user can read the private keys:

   ```bash
   ls -l /etc/wazuh-indexer/certs/ /etc/filebeat/certs/ /etc/wazuh-dashboard/certs/
   ```

4. Record the expiry dates of the certificates. The installer gives the node certificates these names:

   ```bash
   openssl x509 -enddate -noout -in /etc/wazuh-indexer/certs/indexer.pem      # indexer nodes
   openssl x509 -enddate -noout -in /etc/filebeat/certs/wazuh-server.pem      # server nodes
   openssl x509 -enddate -noout -in /etc/wazuh-dashboard/certs/dashboard.pem  # dashboard node
   ```

   Older installations can use other names, for example `filebeat.pem`. Use `ls` to find the names.

5. Renew the certificates before they expire. Use `wazuh-certs-tool.sh` with the root CA key and the certificate procedure in the official documentation. Replace the certificates on one node at a time. Restart each service after the change.

### 4.3 Replace the dashboard certificate

The installer makes a dashboard certificate that browsers do not trust. Replace it with a certificate from your CA.

1. Copy the certificate and the key to `/etc/wazuh-dashboard/certs/`.
2. Set the owner and the permissions:

   ```bash
   chown wazuh-dashboard:wazuh-dashboard /etc/wazuh-dashboard/certs/<CERT>.pem /etc/wazuh-dashboard/certs/<KEY>.pem
   chmod 400 /etc/wazuh-dashboard/certs/<CERT>.pem /etc/wazuh-dashboard/certs/<KEY>.pem
   ```

3. In `/etc/wazuh-dashboard/opensearch_dashboards.yml`, set the file names:

   ```yaml
   server.ssl.certificate: /etc/wazuh-dashboard/certs/<CERT>.pem
   server.ssl.key: /etc/wazuh-dashboard/certs/<KEY>.pem
   ```

4. Restart the dashboard.

### 4.4 Limit network access

1. Set the host firewall on each node. Use the table in [Network ports](#11-network-ports).
2. Let only the dashboard and admin hosts connect to port 55000. Let only the server nodes, the dashboard, and admin hosts connect to port 9200.
3. Do not expose the dashboard to the Internet. Use a VPN or a reverse proxy with strong authentication.

Example with `firewalld` on a server node:

```bash
firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="<AGENT_NET>" port port="1514" protocol="tcp" accept'
firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="<AGENT_NET>" port port="1515" protocol="tcp" accept'
firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="<SERVER_NODES_NET>" port port="1516" protocol="tcp" accept'
firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="<ADMIN_NET>" port port="55000" protocol="tcp" accept'
firewall-cmd --reload
```

Add one rule for each agent network. If agents connect from many networks, open port 1514 and port 1515 to all sources. Then the enrollment password is the only protection for port 1515.

### 4.5 Secure the Wazuh API

The default limits are 50 login attempts and 300 requests each minute. The default block time is 300 seconds. To use stricter limits, edit `/var/ossec/api/configuration/api.yaml` on each server node. Example:

```yaml
access:
  max_login_attempts: 10
  block_time: 600
  max_request_per_minute: 300
```

Do not set `max_request_per_minute` too low. The dashboard sends many API requests.

The API uses a self-signed certificate by default. To use a certificate from your CA, put the files in `/var/ossec/api/configuration/ssl/`. Set the file names in the `https` section of `api.yaml`:

```yaml
https:
  enabled: yes
  key: "server.key"
  cert: "server.crt"
```

After you make named API users with their own roles, do not use the default `wazuh` API user for daily work. Keep its password in your password manager.

After you change `api.yaml`, restart the manager.

### 4.6 Protect agent enrollment

Without a password, any host that can connect to port 1515 can enroll as an agent. Use an enrollment password.

1. On the master server node, write the password to the password file:

   ```bash
    echo '<ENROLLMENT_PASSWORD>' > /var/ossec/etc/authd.pass
   chmod 640 /var/ossec/etc/authd.pass
   chown root:wazuh /var/ossec/etc/authd.pass
   ```

2. In `/var/ossec/etc/ossec.conf`, set `use_password` to `yes`:

   ```xml
   <auth>
     <use_password>yes</use_password>
   </auth>
   ```

3. Restart the manager:

   ```bash
   systemctl restart wazuh-manager
   ```

**NOTE:** If `use_password` is `yes` and `authd.pass` is not there, the manager makes a random password. It writes the password to `/var/ossec/logs/ossec.log`.

By default, the agent does not examine the server certificate during enrollment. A false server can then get the enrollment password. To prevent this, give the manager a certificate from your CA (`<ssl_manager_cert>` and `<ssl_manager_key>` in `<auth>`). Then set `<server_ca_path>` in the `<enrollment>` block of the agents. Follow the official documentation for the full procedure.

### 4.7 Dashboard users and roles

1. Do not use the `admin` account for daily work.
2. Make one account for each person. Use **Indexer management > Security > Internal users**, or connect an identity provider (LDAP or SAML).
3. Give each account the minimum role. For example, give analysts a read-only role.
4. Connect users to Wazuh API roles in **Server management > Security**. This controls the agent and configuration actions that each user can do.
5. Filebeat and the manager use the indexer `admin` user by default. For better security, make a dedicated indexer user with fewer permissions for each of them. Follow the official documentation for the necessary permissions.
6. Back up the users and roles. See [Back up the indexer security configuration](#164-back-up-the-indexer-security-configuration).

### 4.8 Agent remote commands

Commands in a shared `agent.conf` run on the agents as `root` or `SYSTEM`. By default, agents do not accept these commands.

**CAUTION:** Do not set the `*.remote_commands` options to `1` without a specific reason. If an option is `1`, a person with write access to the shared configuration can run commands on all agents in the group.

Keep these options at `0` in `/var/ossec/etc/local_internal_options.conf` on the agents:

```ini
logcollector.remote_commands=0
wazuh_command.remote_commands=0
sca.remote_commands=0
```

---

## 5. Enroll agents

### 5.1 Rules for agents

- The agent version must be the same as, or older than, the server version. A newer agent cannot connect.
- Each agent must have a unique name. By default, the agent uses the hostname.
- Install a specific package version. Do not install the "latest" version without a check.
- The installation commands contain the enrollment password. Use the shell preparation steps in [Change the passwords](#41-change-the-passwords).
- The agent package can write the enrollment password in clear text to `authd.pass` on the agent. After enrollment, remove this file from the agent. Change the enrollment password at regular intervals.

### 5.2 Linux agent (Debian and Ubuntu)

1. Add the Wazuh package repository:

   ```bash
   curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import
   chmod 644 /usr/share/keyrings/wazuh.gpg
   echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
   apt-get update
   ```

2. Install the agent. Set the server address, the enrollment password, and the group:

   ```bash
    WAZUH_MANAGER='<MANAGER_IP>' \
   WAZUH_REGISTRATION_PASSWORD='<ENROLLMENT_PASSWORD>' \
   WAZUH_AGENT_GROUP='linux' \
   apt-get install wazuh-agent=<VERSION>-1
   ```

3. Start the agent:

   ```bash
   systemctl daemon-reload
   systemctl enable --now wazuh-agent
   ```

4. Deactivate the package repository. Use the commands in [Stop automatic upgrades](#33-stop-automatic-upgrades).

### 5.3 Linux agent (RHEL-type)

1. Add the Wazuh package repository:

   ```bash
   rpm --import https://packages.wazuh.com/key/GPG-KEY-WAZUH
   cat > /etc/yum.repos.d/wazuh.repo << 'EOF'
   [wazuh]
   gpgcheck=1
   gpgkey=https://packages.wazuh.com/key/GPG-KEY-WAZUH
   enabled=1
   name=EL-$releasever - Wazuh
   baseurl=https://packages.wazuh.com/4.x/yum/
   protect=1
   EOF
   ```

2. Install the agent:

   ```bash
    WAZUH_MANAGER='<MANAGER_IP>' \
   WAZUH_REGISTRATION_PASSWORD='<ENROLLMENT_PASSWORD>' \
   WAZUH_AGENT_GROUP='linux' \
   dnf install -y wazuh-agent-<VERSION>-1
   ```

3. Start the agent. Use the commands in step 3 of [Linux agent (Debian and Ubuntu)](#52-linux-agent-debian-and-ubuntu).
4. Deactivate the package repository. Use the commands in [Stop automatic upgrades](#33-stop-automatic-upgrades).

### 5.4 Windows agent

1. Download the MSI package for your server version from the Wazuh packages site.
2. Open an administrator PowerShell window. Stop the history file for this session. PowerShell keeps a history file, and the next command contains the enrollment password:

   ```powershell
   Set-PSReadLineOption -HistorySaveStyle SaveNothing
   ```

3. Install the agent:

   ```powershell
   msiexec.exe /i wazuh-agent-<VERSION>-1.msi /q WAZUH_MANAGER='<MANAGER_IP>' WAZUH_REGISTRATION_PASSWORD='<ENROLLMENT_PASSWORD>' WAZUH_AGENT_GROUP='windows'
   ```

4. Start the service:

   ```powershell
   NET START Wazuh
   ```

The agent files are in `C:\Program Files (x86)\ossec-agent\`.

### 5.5 Enroll an agent manually

Use this procedure if you installed the agent without the enrollment variables.

1. On the agent, open `/var/ossec/etc/ossec.conf`. Set the server address:

   ```xml
   <client>
     <server>
       <address><MANAGER_IP></address>
     </server>
   </client>
   ```

2. Enroll the agent:

   ```bash
    /var/ossec/bin/agent-auth -m <MANAGER_IP> -P '<ENROLLMENT_PASSWORD>' -G linux
   ```

3. Restart the agent:

   ```bash
   systemctl restart wazuh-agent
   ```

### 5.6 Make sure that the agent is connected

On the server, run:

```bash
/var/ossec/bin/agent_control -l
```

The agent status must be `Active`. If the status is `Never connected` or `Disconnected`, see [Find and repair problems](#18-find-and-repair-problems).

### 5.7 Remove an agent

1. Stop the agent on the endpoint. Remove the package.
2. On the master server node, remove the agent key:

   ```bash
   /var/ossec/bin/manage_agents -r <AGENT_ID>
   ```

To remove all agents that are disconnected for more than 30 days, use the API:

```bash
curl -k -X DELETE -H "Authorization: Bearer $TOKEN" \
  "https://localhost:55000/agents?agents_list=all&status=disconnected&older_than=30d&purge=true"
```

For the token, see [Wazuh API](#155-wazuh-api). The command removes the agents one time. To remove these agents at regular intervals, run it from a scheduled job.

---

## 6. Agent groups and central configuration

A group is a set of agents that receive the same configuration. Each agent is in the `default` group if you do not put it in a different group.

### 6.1 Manage groups

| Task | Command (on the master server node) |
|---|---|
| Make a group | `/var/ossec/bin/agent_groups -a -g <GROUP> -q` |
| List the groups | `/var/ossec/bin/agent_groups -l` |
| Add an agent to a group | `/var/ossec/bin/agent_groups -a -i <AGENT_ID> -g <GROUP> -q` |
| List the agents in a group | `/var/ossec/bin/agent_groups -l -g <GROUP>` |
| Remove an agent from a group | `/var/ossec/bin/agent_groups -r -i <AGENT_ID> -g <GROUP> -q` |

An agent can be in more than one group. The agent merges the configurations in the sequence that you added the groups. A value in the last group has priority.

### 6.2 Edit the shared configuration

The shared configuration of a group is in `/var/ossec/etc/shared/<GROUP>/agent.conf`. When this file changes, the server sends it to the agents. The agents then restart automatically.

**CAUTION:** Do not edit `agent.conf` in the shared directory directly. An error in the file can stop the agents in the group. Edit a copy. Examine the copy before you put it in the shared directory.

1. On the master server node, copy the file to a work location. The cluster replaces changes that you make on a worker node.

   ```bash
   cp /var/ossec/etc/shared/<GROUP>/agent.conf /root/agent.conf.new
   ```

2. Edit the copy. Use the `os`, `name`, or `profile` attributes to limit a block to some agents:

   ```xml
   <agent_config os="Linux">
     <localfile>
       <log_format>syslog</log_format>
       <location>/var/log/nginx/error.log</location>
     </localfile>
     <syscheck>
       <directories realtime="yes">/etc/nginx</directories>
     </syscheck>
   </agent_config>
   ```

3. Make sure that the syntax of the copy is correct:

   ```bash
   /var/ossec/bin/verify-agent-conf -f /root/agent.conf.new
   ```

4. Put the copy in the shared directory. Set the owner and the permissions:

   ```bash
   install -o wazuh -g wazuh -m 660 /root/agent.conf.new /var/ossec/etc/shared/<GROUP>/agent.conf
   ```

5. Make sure that the agents in the group are `Active` after the restart. Use `agent_control -l`.

Test each change on a small test group first.

**NOTE:** The shared configuration has priority over the local `ossec.conf` on the agent.

---

## 7. Manager configuration

The main configuration file is `/var/ossec/etc/ossec.conf`. After each change, restart the manager:

```bash
systemctl restart wazuh-manager
```

In a server cluster, keep `ossec.conf` the same on all nodes, except for the `<cluster>` block. The cluster does not synchronize `ossec.conf`.

To restart all nodes of a server cluster, restart `wazuh-manager` on each node. Or use the API from the master node:

```bash
curl -k -X PUT -H "Authorization: Bearer $TOKEN" "https://localhost:55000/cluster/restart"
```

### 7.1 Important blocks

| Block | Function |
|---|---|
| `<global>` | General settings: archives, email, the white list for active response |
| `<alerts>` | The minimum rule level for an alert in the log and in email |
| `<remote>` | The ports and protocols for agent connections and syslog |
| `<auth>` | Agent enrollment settings |
| `<cluster>` | Server cluster settings |
| `<vulnerability-detection>` | Vulnerability detection |
| `<indexer>` | Connection from the manager to the indexer |
| `<syscheck>` | File integrity monitoring on the server host |
| `<localfile>` | Log files on the server host |
| `<command>`, `<active-response>` | Active response |
| `<integration>` | External integrations |

### 7.2 Alert levels

Rules have levels from 0 to 15. The default minimum level for an alert is 3.

```xml
<alerts>
  <log_alert_level>3</log_alert_level>
  <email_alert_level>12</email_alert_level>
</alerts>
```

| Level | Description |
|---|---|
| 0 | Ignored. No alert. |
| 1–4 | Low. System notifications, low-importance events. |
| 5–7 | Medium. User errors, policy violations. |
| 8–11 | High. Attacks that are possible, first-time events, integrity changes. |
| 12–15 | Critical. Attacks that are probably successful, high-importance changes. |

Do not increase `log_alert_level` to decrease the data volume. Tune the rules instead. If you increase the level, the system does not store the low-level alerts. Then you cannot search them during an investigation.

### 7.3 Archives

Archives keep all events, also the events that do not cause an alert. Use archives for forensic analysis.

**CAUTION:** Make sure that you have enough disk space and a retention policy before you start archives. Archives can be 10 to 100 times larger than the alerts.

1. In `ossec.conf`, set:

   ```xml
   <global>
     <logall_json>yes</logall_json>
   </global>
   ```

2. Restart the manager.
3. To send archives to the indexer, edit `/etc/filebeat/filebeat.yml`. Set `archives` to `enabled: true` in the Wazuh module:

   ```yaml
   filebeat.modules:
     - module: wazuh
       alerts:
         enabled: true
       archives:
         enabled: true
   ```

4. Restart Filebeat.
5. In the dashboard, make an index pattern for `wazuh-archives-*` in **Dashboards Management > Index patterns**. Use `timestamp` as the time field.

### 7.4 Server cluster

The master node controls enrollment, groups, and shared configuration. Worker nodes receive agent events.

```xml
<cluster>
  <name>wazuh</name>
  <node_name>server-2</node_name>
  <node_type>worker</node_type>
  <key><32_CHARACTER_KEY></key>
  <port>1516</port>
  <bind_addr>0.0.0.0</bind_addr>
  <nodes>
    <node><MASTER_IP></node>
  </nodes>
  <hidden>no</hidden>
  <disabled>no</disabled>
</cluster>
```

- Use the same `key` on all nodes. Make the key with `openssl rand -hex 16`.
- Put a TCP load balancer in front of the worker nodes for port 1514. Point the agents to the load balancer.
- Send port 1515 (enrollment) to the master node. This is the recommended configuration. Configure this on the load balancer, or set the enrollment address on the agents to the master: `<client><enrollment><manager_address><MASTER_IP></manager_address></enrollment></client>`.

---

## 8. Log collection

### 8.1 Collect a log file

Add a `<localfile>` block to the agent configuration:

```xml
<localfile>
  <log_format>syslog</log_format>
  <location>/var/log/app/app.log</location>
</localfile>
```

Common values for `log_format`:

| Value | Use for |
|---|---|
| `syslog` | Plain text logs, one event on each line |
| `json` | JSON logs, one object on each line |
| `multi-line-regex` | Events that have more than one line, for example Java stack traces |
| `eventchannel` | Windows event channels |
| `journald` | systemd journal. Only recent 4.x versions can read it. Read the documentation for your version. |
| `audit` | Linux audit logs |

Windows event channel example:

```xml
<localfile>
  <location>Microsoft-Windows-Sysmon/Operational</location>
  <log_format>eventchannel</log_format>
</localfile>
```

### 8.2 Receive syslog from network devices

1. On the server, add a `<remote>` block. Do not remove the block for agent connections:

   ```xml
   <remote>
     <connection>syslog</connection>
     <port>514</port>
     <protocol>udp</protocol>
     <allowed-ips><DEVICE_NET>/24</allowed-ips>
     <local_ip><SERVER_IP></local_ip>
   </remote>
   ```

2. Restart the manager.
3. Open port 514 in the firewall only for the device network.

**NOTE:** For high syslog volume, send syslog to `rsyslog` on the server first. Write it to a file and collect the file with `<localfile>`. This prevents event loss when the manager restarts.

---

## 9. File integrity monitoring

File integrity monitoring (FIM) finds changes to files and to the Windows registry. The module name in the configuration is `syscheck`.

### 9.1 Basic configuration

```xml
<syscheck>
  <disabled>no</disabled>
  <frequency>43200</frequency>
  <directories check_all="yes">/etc,/usr/bin,/usr/sbin</directories>
  <directories check_all="yes" realtime="yes">/var/www/html</directories>
  <ignore>/etc/mtab</ignore>
  <ignore type="sregex">.log$|.swp$</ignore>
</syscheck>
```

| Option | Effect |
|---|---|
| `frequency` | Time between full scans, in seconds. Default: 43200 (12 hours). |
| `realtime="yes"` | Report changes immediately. Use it only on a small set of directories. |
| `whodata="yes"` | Report the user and the process that changed the file. On Linux, `auditd` is necessary. |
| `report_changes="yes"` | Show the changed lines of text files. |

### 9.2 Protect secrets in FIM

With `report_changes="yes"`, Wazuh keeps a copy of each file. The alert shows the changed lines.

**CAUTION:** Do not use `report_changes` on files that contain passwords or keys. The alert sends the secret to the indexer.

If a directory with `report_changes` contains such files, add a `<nodiff>` entry for each file:

```xml
<nodiff>/etc/ssl/private/server.key</nodiff>
```

### 9.3 Decrease FIM noise

1. Ignore files that change frequently, for example caches and logs.
2. Use `realtime` only on directories with few changes.
3. Use `<synchronization>` defaults. Do not decrease the interval.

---

## 10. Configuration assessment and vulnerability detection

### 10.1 Security configuration assessment (SCA)

SCA compares the endpoint configuration with policies, for example CIS benchmarks. It is active by default. The results are in the dashboard for each agent.

- The policy files are in `/var/ossec/ruleset/sca/` on the agent.
- To add a custom policy, copy it to the agent. Add it to the `<sca>` block in the local `ossec.conf` of the agent:

  ```xml
  <sca>
    <policies>
      <policy>/var/ossec/etc/custom-sca/my-policy.yml</policy>
    </policies>
  </sca>
  ```

**NOTE:** A custom policy with command checks in a shared `agent.conf` operates only with `sca.remote_commands=1`. Section [Agent remote commands](#48-agent-remote-commands) tells you to keep this value at `0`. For this reason, put custom policies in the local `ossec.conf`.

### 10.2 Vulnerability detection

In Wazuh 4.8 and later, the manager compares the package inventory of each agent with the Wazuh CTI feed.

1. Make sure that the `syscollector` module is active on the agents. It is active by default.
2. In `ossec.conf` on each server node, set:

   ```xml
   <vulnerability-detection>
     <enabled>yes</enabled>
     <index-status>yes</index-status>
     <feed-update-interval>60m</feed-update-interval>
   </vulnerability-detection>
   ```

3. Make sure that the `<indexer>` block has the correct indexer addresses and certificates. Use the certificate file names on your server:

   ```xml
   <indexer>
     <enabled>yes</enabled>
     <hosts>
       <host>https://<INDEXER_IP>:9200</host>
     </hosts>
     <ssl>
       <certificate_authorities>
         <ca>/etc/filebeat/certs/root-ca.pem</ca>
       </certificate_authorities>
       <certificate>/etc/filebeat/certs/wazuh-server.pem</certificate>
       <key>/etc/filebeat/certs/wazuh-server-key.pem</key>
     </ssl>
   </indexer>
   ```

   For an indexer cluster, add one `<host>` line for each indexer node.
4. Store the indexer credentials in the Wazuh keystore:

   ```bash
   echo '<INDEXER_USER>' | /var/ossec/bin/wazuh-keystore -f indexer -k username
   echo '<INDEXER_PASSWORD>' | /var/ossec/bin/wazuh-keystore -f indexer -k password
   ```

5. Restart the manager.

The manager must have HTTPS access to `cti.wazuh.com`. If the manager has no Internet access, use the offline update procedure in the official documentation.

---

## 11. Custom decoders and rules

### 11.1 Rules for custom content

- Put custom decoders in `/var/ossec/etc/decoders/`. Put custom rules in `/var/ossec/etc/rules/`.
- Do not edit the files in `/var/ossec/ruleset/`. An upgrade replaces them.
- Use rule IDs from 100000 to 120000 for custom rules.
- Keep the custom files in a version control system.
- In a server cluster, edit the files on the master node. The cluster copies them to the workers. The workers use the new files only after a restart. Restart all nodes. See [Manager configuration](#7-manager-configuration).

### 11.2 Write a decoder

Example log line in syslog format:

```text
Dec  1 10:00:00 web01 myapp: login failed user=alice src=203.0.113.5
```

The Wazuh pre-decoder gets the timestamp, the hostname (`web01`), and the program name (`myapp`) from the syslog header. The decoder uses the program name.

Decoder in `/var/ossec/etc/decoders/local_decoder.xml`:

```xml
<decoder name="myapp">
  <program_name>^myapp$</program_name>
</decoder>

<decoder name="myapp-login">
  <parent>myapp</parent>
  <regex>login (\S+) user=(\S+) src=(\S+)</regex>
  <order>result, dstuser, srcip</order>
</decoder>
```

`dstuser` and `srcip` are standard Wazuh fields. `result` is a custom field.

### 11.3 Write a rule

Rule in `/var/ossec/etc/rules/local_rules.xml`:

```xml
<group name="myapp,authentication,">
  <rule id="100100" level="5">
    <decoded_as>myapp</decoded_as>
    <field name="result">^failed$</field>
    <description>myapp: login failed for $(dstuser).</description>
    <group>authentication_failed,</group>
  </rule>

  <rule id="100101" level="10" frequency="8" timeframe="120">
    <if_matched_sid>100100</if_matched_sid>
    <same_srcip />
    <description>myapp: 8 failed logins from $(srcip) in 120 seconds.</description>
    <mitre>
      <id>T1110</id>
    </mitre>
    <group>authentication_failures,</group>
  </rule>
</group>
```

### 11.4 Change a default rule

Do not edit the default rule file. Use `overwrite="yes"` in `local_rules.xml`.

**CAUTION:** Copy the full original rule. The new rule replaces all of the original rule. If you remove a `<group>`, `<mitre>`, or compliance tag (for example `pci_dss` or `gdpr`), the dashboards and compliance reports lose these alerts.

1. Find the rule in `/var/ossec/ruleset/rules/`:

   ```bash
   grep -rn 'id="5710"' /var/ossec/ruleset/rules/
   ```

2. Copy the full rule to `local_rules.xml`.
3. Add `overwrite="yes"`.
4. Change only the value that you must change. In this example, the level changes from 5 to 7:

   ```xml
   <rule id="5710" level="7" overwrite="yes">
     <!-- All the original options, groups, and compliance tags, without change -->
   </rule>
   ```

Do not set a default security rule to level 0. This stops the alert on all agents.

To ignore one specific event that makes noise, write a child rule with level 0. Make the conditions as specific as possible:

```xml
<rule id="100200" level="0">
  <if_sid>5710</if_sid>
  <srcip>10.10.0.15</srcip>
  <description>Ignore the internal scanner.</description>
</rule>
```

### 11.5 Test decoders and rules

**CAUTION:** Do steps 1 to 3 before you restart the manager. An error in a rule file stops `wazuh-analysisd`. Then the manager does not process events.

1. Start the test tool:

   ```bash
   /var/ossec/bin/wazuh-logtest
   ```

2. Paste a log line. The tool shows the decoder, the fields, and the rule.
3. Test the full configuration:

   ```bash
   /var/ossec/bin/wazuh-analysisd -t
   ```

4. If there is no error, restart the manager. In a server cluster, wait until the files are on the workers. Then restart all nodes.

---

## 12. Active response

Active response runs a script on an agent or on the server when a rule fires. For example, it blocks an IP address in the firewall.

**CAUTION:** Add your management networks to the white list before you activate a response. Start with a short timeout. An incorrect active response can block administrators, users, or critical systems.

Custom response scripts go in `/var/ossec/active-response/bin/` on the agents. Include them in your backup.

### 12.1 Configure a response

1. Make sure that `ossec.conf` on the server defines the command. The default `ossec.conf` defines `firewall-drop`:

   ```xml
   <command>
     <name>firewall-drop</name>
     <executable>firewall-drop</executable>
     <timeout_allowed>yes</timeout_allowed>
   </command>
   ```

2. Add the networks that the response must never block:

   ```xml
   <global>
     <white_list>127.0.0.1</white_list>
     <white_list><ADMIN_NET>/24</white_list>
   </global>
   ```

3. Add the response:

   ```xml
   <active-response>
     <disabled>no</disabled>
     <command>firewall-drop</command>
     <location>local</location>
     <rules_id>100101</rules_id>
     <timeout>600</timeout>
   </active-response>
   ```

4. Restart the manager.

| `location` value | The response runs on |
|---|---|
| `local` | The agent that sent the event |
| `server` | The server |
| `defined-agent` | One agent. Set `<agent_id>`. |
| `all` | All agents. Use this value only when it is necessary. |

### 12.2 Make sure that the response operates

On the agent, read the active response log:

```bash
tail -f /var/ossec/logs/active-responses.log
```

---

## 13. Notifications and integrations

### 13.1 Email

Wazuh cannot use SMTP authentication. Use a local mail relay, for example Postfix. The relay sends the messages to your mail server.

```xml
<global>
  <email_notification>yes</email_notification>
  <smtp_server>localhost</smtp_server>
  <email_from>wazuh@example.com</email_from>
  <email_to>soc@example.com</email_to>
  <email_maxperhour>12</email_maxperhour>
</global>
```

### 13.2 Slack, PagerDuty, and other services

**CAUTION:** Keep the webhook URL secret. A person with the URL can send messages to your channel. Do not make `ossec.conf` readable by all users. The default permissions are `660` with the owner `root:wazuh`.

```xml
<integration>
  <name>slack</name>
  <hook_url><WEBHOOK_URL></hook_url>
  <level>10</level>
  <alert_format>json</alert_format>
</integration>
```

Use a high `level` or a `rule_id` filter. A low level sends too many messages.

Custom integration scripts go in `/var/ossec/integrations/`. Include them in your backup.

---

## 14. Indexer data management

### 14.1 Index names

| Index pattern | Content |
|---|---|
| `wazuh-alerts-4.x-*` | Alerts. One index each day. |
| `wazuh-archives-4.x-*` | Archives, if active. One index each day. |
| `wazuh-states-vulnerabilities-*` | The current vulnerability state |
| `wazuh-monitoring-*`, `wazuh-statistics-*` | Agent status and server statistics |

### 14.2 Set a retention policy

Without a retention policy, the indexer keeps all indices until the disk is full.

**CAUTION:** Make a snapshot before you apply a policy to old indices. See [Back up the indexer data](#163-back-up-the-indexer-data). The delete action removes the data permanently. Make sure that the retention period agrees with your legal and compliance requirements.

1. In the dashboard, go to **Indexer management > Index Management > State management policies**.
2. Make a policy. Set the policy ID, for example `wazuh-retention`. Use this ID as `<POLICY_NAME>` in step 3. Use this JSON. Change `90d` to your retention period:

   ```json
   {
     "policy": {
       "description": "Delete Wazuh alerts after 90 days",
       "default_state": "hot",
       "states": [
         {
           "name": "hot",
           "actions": [],
           "transitions": [
             { "state_name": "delete", "conditions": { "min_index_age": "90d" } }
           ]
         },
         {
           "name": "delete",
           "actions": [ { "delete": {} } ],
           "transitions": []
         }
       ],
       "ism_template": [
         { "index_patterns": ["wazuh-alerts-*", "wazuh-archives-*", "wazuh-monitoring-*", "wazuh-statistics-*"], "priority": 100 }
       ]
     }
   }
   ```

3. The `ism_template` applies the policy only to new indices. To apply it to the current indices, run this in **Indexer management > Dev Tools**:

   ```text
   POST _plugins/_ism/add/wazuh-alerts-*
   { "policy_id": "<POLICY_NAME>" }

   POST _plugins/_ism/add/wazuh-archives-*
   { "policy_id": "<POLICY_NAME>" }
   ```

### 14.3 Shard count

The default Wazuh template makes 3 primary shards for each daily index. One year of alerts makes approximately 1095 shards. The default limit is 1000 shards for each node. At the limit, the indexer does not accept new indices and you lose alerts.

Do not edit `/etc/filebeat/wazuh-template.json` for this change. An upgrade replaces that file. Then the indexer uses 3 shards again. It does not show a warning.

Instead, add a second index template with a higher `order`. The indexer applies its settings after the Wazuh template. Run this in **Indexer management > Dev Tools**:

```text
PUT _template/wazuh-shards
{
  "order": 10,
  "index_patterns": ["wazuh-alerts-4.x-*", "wazuh-archives-4.x-*"],
  "settings": {
    "index.number_of_shards": 1,
    "index.number_of_replicas": 0
  }
}
```

- For a single-node indexer, use 1 shard and 0 replicas.
- For a cluster with 2 or more indexer nodes, set `index.number_of_replicas` to `1`. Then each shard has a copy on a different node.

**NOTE:** The template applies only to new indices. The indexer makes the next daily index with the new settings.

To see the shard count:

```text
GET _cluster/health?filter_path=active_shards,status
```

### 14.4 Disk watermarks

The indexer uses three disk limits:

| Limit | Default | Effect |
|---|---|---|
| Low | 85% | No new shards on the node |
| High | 90% | The indexer moves shards away from the node |
| Flood stage | 95% | The indices become read-only. Filebeat cannot send new alerts. Alerts are lost if this continues after the log files rotate. |

If the indices become read-only:

1. Make disk space available. Delete old indices or add disk.
2. Wait some minutes. The indexer removes the block automatically when the disk use goes below the high watermark.
3. If the block stays, remove it manually. Remove it from the Wazuh indices and from the dashboard indices:

   ```text
   PUT wazuh-*/_settings
   { "index.blocks.read_only_allow_delete": null }

   PUT .kibana*/_settings
   { "index.blocks.read_only_allow_delete": null }
   ```

   If the dashboard does not operate, send the requests with `curl`. See [Upgrade the indexer](#172-upgrade-the-indexer) for the `curl` format.

4. Make sure that new alerts arrive in the dashboard.

### 14.5 Java heap

Set the heap in `/etc/wazuh-indexer/jvm.options`:

```text
-Xms4g
-Xmx4g
```

- Set `-Xms` and `-Xmx` to the same value.
- Use half of the RAM of the host.
- Do not set more than 31 GB.

Restart the indexer after the change.

### 14.6 Local log files on the server

The manager keeps these local files:

| Directory | Content |
|---|---|
| `/var/ossec/logs/alerts/` | Alerts |
| `/var/ossec/logs/archives/` | Archives |
| `/var/ossec/logs/wazuh/` | Old `ossec.log` files |
| `/var/ossec/logs/api/` | Old `api.log` files |

Each day, the manager moves the files to a `<YEAR>/<MONTH>/` subdirectory and compresses them. The manager deletes old `ossec.log` files after 31 days (internal option `monitord.keep_log_days`). It does not delete alerts, archives, or API logs.

**CAUTION:** Make sure that the retention period agrees with your compliance requirements. The job deletes the files permanently. These files can be the only full record of events.

Add a cron job to delete old files. Example for 30 days:

```bash
cat > /etc/cron.daily/wazuh-log-cleanup << 'EOF'
#!/bin/sh
D="/var/ossec/logs/alerts/ /var/ossec/logs/archives/ /var/ossec/logs/wazuh/ /var/ossec/logs/api/"
# -mindepth 2: only the files in the YEAR/MONTH subdirectories, not the current files
find $D -mindepth 2 -type f -mtime +30 -delete
find $D -mindepth 1 -type d -empty -delete
EOF
chmod 755 /etc/cron.daily/wazuh-log-cleanup
```

---

## 15. Health checks

### 15.1 Services

| Node | Command |
|---|---|
| Server | `systemctl status wazuh-manager filebeat` |
| Server | `/var/ossec/bin/wazuh-control status` |
| Indexer | `systemctl status wazuh-indexer` |
| Dashboard | `systemctl status wazuh-dashboard` |
| Agent | `systemctl status wazuh-agent` |

### 15.2 Server

```bash
# Server cluster nodes
/var/ossec/bin/cluster_control -l

# Agent summary
/var/ossec/bin/agent_control -l

# The last 50 errors and warnings
grep -E "ERROR|WARNING|CRITICAL" /var/ossec/logs/ossec.log | tail -50
```

### 15.3 Filebeat

```bash
filebeat test output
```

All lines must show `OK`. If a line does not show `OK`, Filebeat cannot send alerts to the indexer.

### 15.4 Indexer

```bash
curl --cacert /etc/wazuh-indexer/certs/root-ca.pem -u admin "https://<INDEXER_IP>:9200/_cluster/health?pretty"
```

Run the command on an indexer node. On a server node, use `--cacert /etc/filebeat/certs/root-ca.pem`. The command asks for the password.

| Status | Description | Action |
|---|---|---|
| `green` | All shards are assigned. | None. |
| `yellow` | All primary shards are assigned. Some replicas are not. | Normal on a single node with replicas set to 1. Set replicas to 0, or add a node. |
| `red` | One or more primary shards are not assigned. | Data is not available. Find the cause immediately. |

To find the cause of unassigned shards:

```text
GET _cluster/allocation/explain
```

Other queries:

```text
GET _cat/nodes?v
GET _cat/allocation?v
GET _cat/indices/wazuh-alerts-*?v&s=index
```

### 15.5 Wazuh API

1. Get a token. The command asks for the password:

   ```bash
   TOKEN=$(curl -s -u wazuh -k -X POST "https://localhost:55000/security/user/authenticate?raw=true")
   ```

2. Use the token:

   ```bash
   curl -s -k -H "Authorization: Bearer $TOKEN" "https://localhost:55000/agents/summary/status?pretty=true"
   ```

The token expires after 900 seconds by default.

**NOTE:** `-k` does not examine the API certificate. Use it only on `localhost`. From other hosts, use `--cacert` with the CA certificate of the API.

### 15.6 Agent queue

If an agent gets more events than it can send, it loses events. The agent writes `Agent buffer is full` to its log.

Adjust the buffer in the agent configuration:

```xml
<client_buffer>
  <disabled>no</disabled>
  <queue_size>10000</queue_size>
  <events_per_second>500</events_per_second>
</client_buffer>
```

Decrease the noise at the source first. A larger buffer only makes the problem occur later.

---

## 16. Backup and restore

### 16.1 What to back up

| Node | Path | Content |
|---|---|---|
| Server | `/var/ossec/etc/` | Configuration, `client.keys`, custom rules and decoders, shared group files, `authd.pass` |
| Server | `/var/ossec/api/configuration/` | API configuration and security settings |
| Server | `/var/ossec/queue/db/` | Agent database, groups |
| Server | `/var/ossec/queue/rids/`, `/var/ossec/queue/agents-timestamp`, `/var/ossec/queue/fts/` | Agent message counters, enrollment times, first-time event data |
| Server | `/var/ossec/active-response/bin/` | Custom active response scripts |
| Server | `/var/ossec/integrations/` | Custom integration scripts |
| Server | `/etc/filebeat/` | Filebeat configuration, certificates, keystore |
| Indexer | `/etc/wazuh-indexer/` | Configuration, certificates, JVM options |
| Dashboard | `/etc/wazuh-dashboard/` | Configuration, certificates, keystore |
| Dashboard | `/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml` | API connection |
| Indexer | Snapshot | Alerts and other indexed data |
| Indexer | `securityadmin.sh -backup` export | Users, roles, role mappings, LDAP and SAML settings |

`/var/ossec/etc/` also contains the enrollment certificate (`sslmanager.cert` and `sslmanager.key`).

This list does not include the Wazuh keystore with the indexer credentials. After a restore, set the credentials again. See [Restore the server](#165-restore-the-server).

**CAUTION:** Encrypt the backup. Limit access to it. The backup contains keys and passwords.

### 16.2 Back up the server

1. Stop the manager to get a consistent copy of the databases:

   ```bash
   systemctl stop wazuh-manager
   ```

2. Make the archive:

   ```bash
   tar -czpf /backup/wazuh-server-$(date +%F).tar.gz \
     /var/ossec/etc /var/ossec/api/configuration /var/ossec/queue/db \
     /var/ossec/queue/rids /var/ossec/queue/agents-timestamp /var/ossec/queue/fts \
     /var/ossec/active-response/bin /var/ossec/integrations /etc/filebeat
   ```

3. Start the manager:

   ```bash
   systemctl start wazuh-manager
   ```

If you cannot stop the manager, make the archive without the stop. The copy of `/var/ossec/queue/db/` can then be inconsistent.

### 16.3 Back up the indexer data

1. On each indexer node, set the snapshot path in `/etc/wazuh-indexer/opensearch.yml`:

   ```yaml
   path.repo: ["/mnt/wazuh-snapshots"]
   ```

   In a cluster, this path must be a shared file system that all nodes can write to. On an NFS share, the `wazuh-indexer` user must have the same UID and GID on all nodes.

   Give the indexer user write access to the directory:

   ```bash
   chown -R wazuh-indexer:wazuh-indexer /mnt/wazuh-snapshots
   ```

2. Restart the indexer nodes one at a time.
3. Register the snapshot repository:

   ```text
   PUT _snapshot/wazuh-backup
   { "type": "fs", "settings": { "location": "/mnt/wazuh-snapshots" } }
   ```

4. Make a snapshot:

   ```text
   PUT _snapshot/wazuh-backup/snapshot-2026-12-24
   { "indices": "wazuh-alerts-*,wazuh-archives-*,wazuh-states-*", "include_global_state": false }
   ```

5. Make sure that the snapshot state is `SUCCESS`:

   ```text
   GET _snapshot/wazuh-backup/snapshot-2026-12-24
   ```

6. For automatic snapshots, use **Indexer management > Index Management > Snapshot policies** in the dashboard.

To restore indices from a snapshot:

1. Delete or close the index that has the same name, if it exists. The indexer cannot restore over an open index.
2. Restore the indices:

   ```text
   POST _snapshot/wazuh-backup/snapshot-2026-12-24/_restore
   { "indices": "wazuh-alerts-4.x-2026.12.*", "include_global_state": false }
   ```

3. To restore next to the current data, use a new name. Add `"rename_pattern": "wazuh-alerts-(.+)"` and `"rename_replacement": "wazuh-alerts-restored-$1"` to the request. The new names agree with the `wazuh-alerts-*` index pattern, so the dashboard shows them. If the original indices also exist, the dashboard shows the alerts two times. Delete the restored indices after the investigation. The retention policy can also apply to them, and the indices keep their old creation date. To keep them, remove the policy: `POST _plugins/_ism/remove/wazuh-alerts-restored-*`.

### 16.4 Back up the indexer security configuration

The indexer keeps users, roles, role mappings, and LDAP or SAML settings in the `.opendistro_security` index. The files in `/etc/wazuh-indexer/opensearch-security/` contain only the initial values. The snapshot in 16.3 does not include the security index.

1. On one indexer node, export the security configuration:

   ```bash
   export JAVA_HOME=/usr/share/wazuh-indexer/jdk/
   mkdir -p /backup/indexer-security-$(date +%F)
   bash /usr/share/wazuh-indexer/plugins/opensearch-security/tools/securityadmin.sh \
     -backup /backup/indexer-security-$(date +%F) \
     -h <INDEXER_IP> -icl -nhnv \
     -cacert /etc/wazuh-indexer/certs/root-ca.pem \
     -cert /etc/wazuh-indexer/certs/admin.pem \
     -key /etc/wazuh-indexer/certs/admin-key.pem
   ```

2. Make sure that the directory contains YAML files, for example `internal_users.yml`, `roles.yml`, and `roles_mapping.yml`.
3. Add the directory to your backup.

**CAUTION:** Do not run the restore command on a cluster that has correct users. The restore replaces all users and roles with the content of the directory.

To restore the security configuration, use the same command. Replace `-backup <DIR>` with `-cd <DIR>`.

**NOTE:** The snapshot and this export do not include the dashboard saved objects (custom dashboards, visualizations, and index patterns). To back them up, export them in **Dashboards Management > Saved objects**. Also make a copy of your ISM and snapshot policies (JSON) in your version control system.

### 16.5 Restore the server

1. Install the same Wazuh version on the new host.
2. Stop the manager.
3. Extract the archive to `/`:

   ```bash
   tar -xzpf /backup/wazuh-server-<DATE>.tar.gz -C /
   ```

4. Make sure that the owner of the files is correct:

   ```bash
   chown -R wazuh:wazuh /var/ossec/queue/db
   ```

5. Set the indexer credentials in the Wazuh keystore. Use step 4 of [Vulnerability detection](#102-vulnerability-detection).
6. Start the manager.
7. Make sure that the agents connect. Use `agent_control -l`.

**NOTE:** The agents connect to the IP address or name in their configuration. If the new server has a different IP address, update the DNS record or the agent configuration.

### 16.6 Test the restore

Do a restore test on a test host at least two times each year. A backup that you did not test is not a reliable backup.

---

## 17. Upgrade Wazuh

### 17.1 Rules for upgrades

- Read the release notes for each version between your version and the target version.
- Upgrade in this sequence: indexer, server, dashboard, agents.
- In a server cluster, upgrade the master node first. Then upgrade the worker nodes.
- All indexer, server, and dashboard nodes must have the same version.
- Make a backup and an indexer snapshot before you start.
- Activate the Wazuh package repository for the upgrade. Deactivate it after the upgrade. See [Stop automatic upgrades](#33-stop-automatic-upgrades).

**Upgrades from 4.7 or earlier to 4.8 or later:**

- Replace the old `<vulnerability-detector>` block in `ossec.conf` with the new `<vulnerability-detection>` block. See [Vulnerability detection](#102-vulnerability-detection).
- Add the `<indexer>` block. Store the indexer credentials in the Wazuh keystore.

### 17.2 Upgrade the indexer

**NOTE:** Dev Tools is not available during the upgrade, because you stopped the dashboard. Send the indexer requests with `curl` from an indexer node. Each `curl` command asks for the `admin` password.

1. Stop Filebeat on all server nodes. Stop the dashboard:

   ```bash
   systemctl stop filebeat        # on each server node
   systemctl stop wazuh-dashboard # on the dashboard node
   ```

2. Stop shard allocation for replicas:

   ```bash
   curl --cacert /etc/wazuh-indexer/certs/root-ca.pem -u admin -X PUT "https://<INDEXER_IP>:9200/_cluster/settings" \
     -H 'Content-Type: application/json' \
     -d '{"persistent":{"cluster.routing.allocation.enable":"primaries"}}'
   ```

3. Flush the indices:

   ```bash
   curl --cacert /etc/wazuh-indexer/certs/root-ca.pem -u admin -X POST "https://<INDEXER_IP>:9200/_flush"
   ```

4. Do these steps on each indexer node. Do one node at a time:

   ```bash
   systemctl stop wazuh-indexer
   apt-get install wazuh-indexer=<VERSION>-1    # or: dnf install wazuh-indexer-<VERSION>-1
   systemctl daemon-reload
   systemctl start wazuh-indexer
   ```

   If `apt-get` asks about a changed configuration file (for example `opensearch.yml` or `jvm.options`), keep your version. Type `N`. The `dnf` command keeps your version automatically and writes the new file as `.rpmnew`.

   Make sure that the upgraded node is in the node list before you continue to the next node. Send this request to a node that operates:

   ```bash
   curl --cacert /etc/wazuh-indexer/certs/root-ca.pem -u admin "https://<INDEXER_IP>:9200/_cat/nodes?v"
   ```

5. Start shard allocation again:

   ```bash
   curl --cacert /etc/wazuh-indexer/certs/root-ca.pem -u admin -X PUT "https://<INDEXER_IP>:9200/_cluster/settings" \
     -H 'Content-Type: application/json' \
     -d '{"persistent":{"cluster.routing.allocation.enable":"all"}}'
   ```

6. Wait until the cluster status is `green`, or `yellow` on a single node:

   ```bash
   curl --cacert /etc/wazuh-indexer/certs/root-ca.pem -u admin "https://<INDEXER_IP>:9200/_cluster/health?pretty"
   ```

### 17.3 Upgrade the server

1. Do these steps on each server node. Start with the master node:

   ```bash
   systemctl stop wazuh-manager
   apt-get install wazuh-manager=<VERSION>-1    # or: dnf install wazuh-manager-<VERSION>-1
   systemctl daemon-reload
   systemctl start wazuh-manager
   ```

2. On each server node, update the alerts template and the Filebeat Wazuh module. Do these three actions:

   ```bash
   # 1. Download the alerts template of the target version
   curl -so /etc/filebeat/wazuh-template.json \
     https://raw.githubusercontent.com/wazuh/wazuh/v<VERSION>/extensions/elasticsearch/7.x/wazuh-template.json
   chmod go+r /etc/filebeat/wazuh-template.json

   # 2. Load the template into the indexer
   filebeat setup --index-management -E output.logstash.enabled=false

   # 3. Install the Filebeat Wazuh module, only if the upgrade guide gives a new module version
   curl -s https://packages.wazuh.com/4.x/filebeat/wazuh-filebeat-<MODULE_VERSION>.tar.gz | tar -xvz -C /usr/share/filebeat/module
   ```

   Compare these commands with the official upgrade guide for the target version. The URLs and the module version can change.
3. On each server node, start Filebeat. Then run `filebeat test output`.
4. Make sure that your custom index template (`wazuh-shards`) is still there. See [Shard count](#143-shard-count):

   ```bash
   curl --cacert /etc/filebeat/certs/root-ca.pem -u admin "https://<INDEXER_IP>:9200/_template/wazuh-shards?pretty"
   ```

### 17.4 Upgrade the dashboard

```bash
systemctl stop wazuh-dashboard
apt-get install wazuh-dashboard=<VERSION>-1    # or: dnf install wazuh-dashboard-<VERSION>-1
systemctl daemon-reload
systemctl start wazuh-dashboard
```

The package can replace `opensearch_dashboards.yml`. Compare it with your backup after the upgrade.

### 17.5 Upgrade the agents

From the master server node:

```bash
# List the agents that have an old version
/var/ossec/bin/agent_upgrade -l

# Upgrade one agent
/var/ossec/bin/agent_upgrade -a <AGENT_ID>
```

Upgrade a small group of agents first. Make sure that they connect. Then upgrade the other agents in small groups.

The manager gets the upgrade packages (WPK files) from `packages.wazuh.com`. If the manager has no Internet access, use a local WPK repository. See the official documentation.

---

## 18. Find and repair problems

### 18.1 Log files

| Component | Log |
|---|---|
| Server | `/var/ossec/logs/ossec.log` |
| Server API | `/var/ossec/logs/api.log` |
| Server cluster | `/var/ossec/logs/cluster.log` |
| Agent (Linux) | `/var/ossec/logs/ossec.log` |
| Agent (Windows) | `C:\Program Files (x86)\ossec-agent\ossec.log` |
| Filebeat | `/var/log/filebeat/filebeat` (and the rotated files `filebeat.1`, `filebeat.2`). Use `journalctl -u filebeat` only for service start errors. |
| Indexer | `/var/log/wazuh-indexer/wazuh-cluster.log` |
| Dashboard | `journalctl -u wazuh-dashboard` |

### 18.2 Common problems

| Symptom | Possible cause | Action |
|---|---|---|
| Agent status is `Never connected` | The agent cannot reach port 1514. The manager address is incorrect. | On the agent, run `nc -zv <MANAGER_IP> 1514`. Examine `<address>` in the agent `ossec.conf`. Examine the agent log. |
| Agent enrollment fails with `Invalid password` | The enrollment password is incorrect. | Compare the password with `/var/ossec/etc/authd.pass` on the master. |
| Agent enrollment fails with `Duplicate agent name` | An agent with the same name exists. | Remove the old agent with `manage_agents -r`. Or set a unique name with `WAZUH_AGENT_NAME`. |
| Agent status is `Disconnected` | The agent service stopped. The network has a failure. Two hosts use the same key. | Start the agent. Examine the network. Make sure that no two hosts have the same `client.keys` (for example, from a cloned VM image). |
| The server rejects the agent because its version is newer | The agent version is newer than the server version. | Install an agent with the same version as the server, or upgrade the server. |
| No new alerts in the dashboard | Filebeat stopped. The indexer is read-only. The cluster is at the shard limit. | Run `filebeat test output`. Examine the disk use. Examine the shard count. Make sure that `/var/ossec/logs/alerts/alerts.json` gets new lines. |
| `alerts.json` gets no new lines | `wazuh-analysisd` stopped. A rule file or a decoder file has an error. | Run `/var/ossec/bin/wazuh-control status`. Run `wazuh-analysisd -t`. |
| Dashboard shows `Wazuh API not reachable` | The manager stopped. The API password in `wazuh.yml` is incorrect. A firewall blocks port 55000. | Start the manager. Examine `wazuh.yml`. Run `curl -k https://<SERVER_IP>:55000/` from the dashboard host. |
| Indexer status is `red` | The indexer cannot assign a primary shard. A node stopped or a disk is full. | Run `GET _cluster/allocation/explain`. Start the node or make disk space available. |
| Error `this action would add [x] total shards` | The cluster is at the shard limit. | Apply a retention policy. Decrease shards for each index. See [Shard count](#143-shard-count). |
| Indexer stops with `OutOfMemoryError` | The Java heap is too small. | Increase the heap. See [Java heap](#145-java-heap). Decrease the retention period or add nodes. |
| `wazuh-analysisd: ... queue is full` | The event rate is higher than the server can process. | Decrease noise at the source. Add worker nodes. |
| No vulnerability data | The server cannot reach the CTI feed. The indexer credentials in the keystore are incorrect. | Examine `ossec.log` for `vulnerability-scanner` errors. Make sure that the server can reach `cti.wazuh.com`. |

### 18.3 Debug mode

**CAUTION:** Do not keep debug mode active. It makes very large log files.

1. Add a debug line for one component to `/var/ossec/etc/local_internal_options.conf`:

   ```ini
   wazuh_modules.debug=2
   ```

   Other examples: `analysisd.debug=2`, `remoted.debug=2`, `authd.debug=2`, `syscheck.debug=2`.

2. Restart the service.
3. Get the information from the log.
4. Remove the debug line.
5. Restart the service again.

---

## 19. Routine tasks

### Daily

- [ ] Make sure that new alerts arrive in the dashboard.
- [ ] Examine the indexer cluster status.
- [ ] Examine the number of disconnected agents.
- [ ] Read the critical alerts (level 12 and higher).

### Weekly

- [ ] Examine the disk use on the indexer and server nodes.
- [ ] Read `ossec.log` for errors and warnings.
- [ ] Find the rules that make the most noise. Tune them.
- [ ] Remove the agents of hosts that you removed from service.

### Monthly

- [ ] Examine the shard count and the index sizes.
- [ ] Examine the certificate expiry dates.
- [ ] Read the Wazuh release notes. Plan upgrades.
- [ ] Examine the dashboard users and roles.
- [ ] Make sure that the backups and snapshots are complete.

### Two times each year

- [ ] Do a restore test.
- [ ] Examine the retention policy with the compliance team.

---

## 20. File and command reference

### 20.1 Files on the server

| Path | Content |
|---|---|
| `/var/ossec/etc/ossec.conf` | Main configuration |
| `/var/ossec/etc/local_internal_options.conf` | Internal options that an upgrade does not overwrite |
| `/var/ossec/etc/client.keys` | Agent keys |
| `/var/ossec/etc/authd.pass` | Enrollment password |
| `/var/ossec/etc/rules/local_rules.xml` | Custom rules |
| `/var/ossec/etc/decoders/local_decoder.xml` | Custom decoders |
| `/var/ossec/etc/shared/<GROUP>/agent.conf` | Group configuration |
| `/var/ossec/ruleset/` | Default rules, decoders, and SCA policies. Do not edit. |
| `/var/ossec/logs/alerts/alerts.json` | Current alerts |
| `/var/ossec/logs/archives/archives.json` | Current archives, if active |
| `/var/ossec/api/configuration/api.yaml` | API configuration |
| `/etc/filebeat/filebeat.yml` | Filebeat configuration |
| `/etc/filebeat/wazuh-template.json` | Wazuh index template. An upgrade replaces it. |
| `/var/ossec/active-response/bin/` | Active response scripts |
| `/var/ossec/integrations/` | Integration scripts |

### 20.2 Commands

| Command | Function |
|---|---|
| `wazuh-control status` | Show the status of the manager daemons |
| `agent_control -l` | List agents and status |
| `agent_control -i <ID>` | Show agent details |
| `agent_control -R -u <ID>` | Restart an agent |
| `agent_groups` | Manage groups |
| `manage_agents -r <ID>` | Remove an agent |
| `agent_upgrade -l` | List agents with an old version |
| `cluster_control -l` | List server cluster nodes |
| `verify-agent-conf` | Examine the syntax of `agent.conf` files |
| `wazuh-logtest` | Test decoders and rules |
| `wazuh-analysisd -t` | Test the ruleset and the analysis configuration |
| `wazuh-keystore` | Store indexer credentials |

All commands are in `/var/ossec/bin/`.

---

## Technical terms

ASD-STE100 permits technical names and technical verbs that are specific to a field. The specification lets you use technical verbs for computer processes and applications.

This guide uses the terms in the two tables with these meanings only. Product names, file names, commands, configuration options, and common IT terms are technical names. Examples of common IT terms: certificate, root CA key, firewall, role, policy, cron job, shell history, process list, reverse proxy, VPN, WPK file, inventory, credential, placeholder, debug mode. They are not in the tables.

### Technical verbs

These verbs are computer processes. This guide uses them with the definition that is usual in IT:

activate, assign (a shard), back up, compress, configure, connect (a user to a role), deactivate, decode, delete, download, edit (a file), enable, encrypt, enroll, expire, extract, flush, ignore (an event or a file), install, list (show items), log in, merge, paste, register, renew, restart, restore, run, synchronize, tune (change rules so that they make less noise), update (change to the current value), upgrade

### Technical nouns

| Term | Definition in this guide |
|---|---|
| active response | A script that Wazuh runs automatically when a rule fires |
| agent | The Wazuh software on a monitored endpoint |
| alert | An event that agrees with a rule with a level at or above the alert threshold |
| archive | A copy of all events, also the events that did not cause an alert |
| buffer, queue | Memory that holds events before a process sends or analyzes them |
| cluster | A set of nodes that operate together. Wazuh has a server cluster and an indexer cluster. |
| CTI feed | The vulnerability data that Wazuh publishes |
| daemon | A background process of the manager, for example `wazuh-analysisd` |
| decoder | The definition that gets fields from a raw log line |
| endpoint | A host that has an agent |
| enrollment | The registration of an agent with the server. The agent gets a key. |
| event | One log line or one state change that an agent or a device sends to the server |
| fire (a rule) | A rule fires when an event agrees with all its conditions |
| flush | An operation that writes the data from memory to the disk |
| heap | The memory that the Java process of the indexer uses |
| index, indices | A data set in the indexer, similar to a table in a database |
| keystore | An encrypted file that holds credentials for a service |
| load balancer | A device or service that sends connections to more than one server |
| manager | The Wazuh server service (`wazuh-manager`) |
| node | One host in a cluster |
| noise | Alerts that have no security value |
| package repository | A server from which the package manager (`apt` or `dnf`) installs packages |
| pre-decoder | The first decoder step. It gets the timestamp, the hostname, and the program name from a syslog header. |
| primary shard | The original shard. A replica is a copy of it. |
| replica | A copy of a primary shard on a different node |
| retention | The time that the system keeps data before it deletes it |
| shard | A part of an index. The indexer distributes shards across nodes. |
| snapshot | A backup of indices in a snapshot repository |
| snapshot repository | A storage location for indexer snapshots |
| template | A set of settings that the indexer applies to each new index with a name that agrees with a pattern |
| token | A temporary credential for the Wazuh API |
| watermark | A disk use limit that changes the behavior of the indexer. The highest limit is the flood stage. |
| webhook | A URL that receives messages from Wazuh, for example a Slack channel |
| white list | A list of IP addresses that active response must never block |
| wizard | A dashboard page that guides you through a task in steps |
| worker, master | Server cluster node types. The master controls the cluster. |
