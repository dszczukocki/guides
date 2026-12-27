# n8n workflow creation: practical guide for administrators

25 Dec 2026 · @Den

- [1. About this guide](#1-about-this-guide)
- [2. Prepare the instance](#2-prepare-the-instance)
  - [2.1 Instance settings](#21-examine-the-instance-settings)
  - [2.2 Entra applications](#22-make-the-microsoft-entra-applications)
  - [2.3 Credentials](#23-make-the-credentials-in-n8n)
  - [2.4 Data tables](#24-make-the-data-tables)
  - [2.5 Import files](#25-import-the-workflow-files)
- [3. Rules for all workflows](#3-rules-for-all-workflows)
  - [3.1 How data moves](#31-how-data-moves)
  - [3.2 Error settings](#32-which-error-setting-to-use)
  - [3.3 Standards](#33-standards)
- [4. Workflow 1: error handler](#4-workflow-1-error-handler)
  - [4.1 Build](#41-build-the-workflow) · [4.2 Test](#42-do-a-test)
- [5. Workflow 2: license capacity check](#5-workflow-2-license-capacity-check)
  - [5.1 Build](#51-build-the-workflow) · [5.2 Test](#52-do-a-test)
- [6. Workflow 3: Alertmanager to Jira](#6-workflow-3-alertmanager-to-jira)
  - [6.1 Duplicate prevention](#61-how-the-workflow-prevents-duplicates)
  - [6.2 Start](#62-build-the-start-of-the-workflow)
  - [6.3 Active alerts](#63-build-the-branch-for-active-alerts)
  - [6.4 Resolved alerts](#64-build-the-branch-for-resolved-alerts)
  - [6.5 Final check](#65-build-the-check-at-the-end)
  - [6.6 Alertmanager config](#66-configure-alertmanager)
  - [6.7 Test](#67-do-a-test)
- [7. Workflow 4: offboarding with approval](#7-workflow-4-offboarding-with-approval)
  - [7.1 Safety rules](#71-safety-rules-in-this-workflow)
  - [7.2 Request and checks](#72-build-the-request-and-the-checks)
  - [7.3 Approval](#73-build-the-approval)
  - [7.4 Change and check](#74-build-the-change-and-the-check)
  - [7.5 Test](#75-do-a-test)
- [8. Workflow 5: inactive guest report](#8-workflow-5-inactive-guest-report)
  - [8.1 Build](#81-build-the-workflow) · [8.2 Pagination](#82-set-the-pagination) · [8.3 Code](#83-add-the-code) · [8.4 Test](#84-do-a-test)
- [9. Release and operate](#9-release-and-operate-the-workflows)
  - [9.1 Publish](#91-before-you-publish) · [9.2 Stored data](#92-control-the-stored-data) · [9.3 Backup](#93-make-a-backup) · [9.4 Upgrade](#94-install-a-new-version)
- [10. Troubleshooting](#10-find-and-correct-problems)
- [11. Sources](#11-sources)

This guide shows you how to build five n8n workflows for daily IT operations. Each workflow includes error handling, limits, and tests.

## 1. About this guide

This guide is for administrators who know APIs, JSON, and access control. You do not have to be an n8n expert.

| No. | Workflow | Problem that it solves | What you learn |
| --- | --- | --- | --- |
| 1 | Error handler | No person sees a workflow failure. | Error workflows, a second message path |
| 2 | License capacity check | New employees wait because no license is free. | Schedules, API calls, item filters |
| 3 | Alertmanager to Jira | Repeated alerts make duplicate tickets. | Webhooks, stored state, safe repeats |
| 4 | Offboarding with approval | Accounts stay active after the last day of work. | Forms, approval, checks of the result |
| 5 | Inactive guest report | Old guest accounts keep their access. | Pagination, files, incomplete data |

Build the workflows in this sequence. Workflow 1 is necessary for all the other workflows.

**Versions.** The instructions are for n8n 3.x, self-hosted. Version 3.4.1 was the first stable release, in December 2026. Some screen labels can be different in your release.

**Test status.** The code, expressions, and connections passed tests with sample data in a simulator. They were not tested on an n8n instance or with real services. Do all the tests in this guide on a test instance first.

**Language.** The text follows the writing rules of ASD-STE100 Simplified Technical English. Names of screens, nodes, and products are technical names. These words are technical verbs: *approve*, *authenticate*, *build*, *click*, *configure*, *disable*, *enable*, *execute*, *export*, *import*, *offboard*, *paginate*, *publish*, *register*, *reject*, *restore*, *revoke*, *save*, *sign in*, and *unpublish*.

| Term | Meaning in this guide |
| --- | --- |
| Item | One JSON record that moves from node to node |
| Execution | One complete operation of a workflow, from the trigger to the last node |
| Production execution | An execution that a trigger starts in a published workflow |
| Manual execution | An execution that you start in the editor |
| Credential | A secret that n8n keeps in encrypted form |
| Data table | A table in n8n that keeps data between executions |

## 2. Prepare the instance

### 2.1 Examine the instance settings

Make sure that these environment variables are correct before you build a workflow.

| Setting | Correct value | Why |
| --- | --- | --- |
| Image tag | An exact version, for example `3.6.8` | The `stable` tag can move to a new major version. |
| `N8N_ENCRYPTION_KEY` | A fixed value, with a copy in your password vault | Without this key, you cannot read the credentials in a backup. |
| `WEBHOOK_URL` | The public HTTPS address of n8n | n8n uses it to make webhook and form addresses. |
| `N8N_PROXY_HOPS` | The number of reverse proxies in front of n8n | n8n must know the real address of the client. |
| `GENERIC_TIMEZONE` | Your time zone, for example `Europe/Warsaw` | Schedules use this time zone. |
| `N8N_BLOCK_ENV_ACCESS_IN_NODE` | `true` (the default since version 2.0) | Code cannot read secrets from the environment. |

### 2.2 Make the Microsoft Entra applications

Workflows 2, 4, and 5 use Microsoft Graph. Use two applications. Then an error in a report workflow cannot disable an account.

| Application | Application permissions | Workflows |
| --- | --- | --- |
| `n8n-graph-read` | `LicenseAssignment.Read.All`, `User.Read.All`, `AuditLog.Read.All` | 2 and 5 |
| `n8n-graph-offboarding` | `User.Read.All`, `User.EnableDisableAccount.All`, `User.RevokeSessions.All` | 4 |

1. In Microsoft Entra, register the two applications.
2. Add the application permissions from the table. Do not add delegated permissions.
3. Give administrator consent for the permissions.
4. Make one client secret for each application.
5. Record the end date of each secret in your calendar.

### 2.3 Make the credentials in n8n

| Credential name | Credential type | Data |
| --- | --- | --- |
| `Graph - read only` | OAuth2 API | Application `n8n-graph-read` |
| `Graph - offboarding` | OAuth2 API | Application `n8n-graph-offboarding` |
| `SMTP - operations` | SMTP | A mailbox that only sends messages |
| `Slack - operations` | Slack API | Bot token with the `chat:write` scope, and the signature secret |
| `Jira - automation account` | Jira SW Cloud API | E-mail address and API token of a Jira user account that only n8n uses. Domain: your Jira site |
| `Alertmanager token` | Header Auth | Name: `Authorization`. Value: the word `Bearer`, one space, and a random token of 32 characters or more |
| `Approval form` | Basic Auth | User name and password for the security team only |

For Jira, use a usual user account. Make an API token without scopes. A token with scopes does not operate with the site address. A token of an Atlassian *service account* has the same limit. It must use the address `https://api.atlassian.com/ex/jira/YOUR_CLOUD_ID`. The Jira API token also has an end date. Record this date in your calendar.

For the two OAuth2 credentials, set these values:

- **Grant Type:** `Client Credentials`
- **Access Token URL:** `https://login.microsoftonline.com/YOUR_TENANT_ID/oauth2/v2.0/token`
- **Scope:** `https://graph.microsoft.com/.default`
- **Authentication:** `Body`
- **Allowed HTTP Request Domains:** only `graph.microsoft.com`, if your version shows this field.

⚠️ CAUTION: Do not write a secret in a node parameter or in code. An exported workflow file shows these values as plain text.

### 2.4 Make the data tables

Open **Data tables** in your project. Make these two tables. Set the type of each column to `string`.

| Table | Columns | Workflow |
| --- | --- | --- |
| `alert_tickets` | `fingerprint`, `issue_key`, `alert_name`, `starts_at`, `state` | 3 |
| `offboarding_log` | `execution_id`, `employee`, `ticket`, `requester`, `approver`, `result` | 4 |

### 2.5 Import the workflow files

Five JSON files come with this guide, one for each workflow. If you do not have the files, build each workflow from its tables. The files and the tables describe the same nodes.

1. Make an empty workflow.
2. Open the workflow menu. Click **Import JSON**. Select the file.
3. Open each node that has a warning. Select the credential.
4. Open each data table node. Make sure that it shows the correct table and columns.
5. Replace the example values, such as `example.com`, with your values.
6. Compare each node with the tables in this guide. In workflow 4, make sure that Require Workflow Execute Permission is off.
7. Do not publish the workflow before the tests.

## 3. Rules for all workflows

### 3.1 How data moves

A node receives a list of items and sends a list of items. Most nodes operate one time for each item. Remember these four effects:

- **No items, no operation.** If a node sends no items, the subsequent nodes do not start. The execution is still successful.
- **An API call replaces the data.** After an HTTP Request node, `$json` contains only the API response. Use `$('Node name').item.json` to read the data from before the call.
- **One value or many values.** Use `.item` when the workflow has many items. Use `.first()` when the workflow has only one item.
- **Branches operate one after the other.** n8n completes the top branch before it starts the bottom branch.

### 3.2 Which error setting to use

Open the **Settings** tab of a node to find these options. An incorrect setting can make duplicate records.

| What the node does | Setting | Reason |
| --- | --- | --- |
| It reads data. | **Retry On Fail**: on, 3 tries, 5000 ms | A second read is safe. |
| It sets a fixed state or updates a row, for example “disabled”. | **Retry On Fail**: on, 3 tries, 5000 ms | The result is the same after each try. |
| It makes a new record. | **Retry On Fail**: off. **On Error**: `Continue (using error output)` | A second try can make a duplicate. |
| It finds incorrect input. | `throw new Error('...')` in a Code node | The workflow must stop before it changes data. |

E-mail is an exception. Workflows 1, 2, 4, and 5 try again to send an e-mail. A duplicate message is better than no message.

### 3.3 Standards

- Put values that can change in one **Edit Fields** node with the name `Config`. Put it immediately after the trigger.
- Give each node a name that tells what it does, for example `Disable account`.
- Use `JSON.stringify()` to make a JSON body. Quotation marks in the data then cannot break the request.
- Set the mode of each Code node to **Run Once for All Items**.
- Keep the time of each Code node below 60 seconds. This is the default limit in n8n 3.x.
- In the settings of each workflow, set **Error Workflow** to `OPS - Error handler`.

For each **HTTP Request** node, set the **Timeout** option to `30000` ms.

Use these settings for each **Send Email** node:

- **Credential:** `SMTP - operations`
- **From Email:** the address of the mailbox in this credential
- **Email Format:** `Text`
- **Append n8n Attribution:** off
- **Retry On Fail:** on, 3 tries, 5000 ms

## 4. Workflow 1: error handler

This workflow sends a Slack message when a production execution of a different workflow stops with an error. If Slack does not accept the message, the workflow sends an e-mail.

File: `1-error-handler.json`

### 4.1 Build the workflow

| Step | Node name | Node type | Settings |
| --- | --- | --- | --- |
| 1 | `Error Trigger` | Error Trigger | No settings |
| 2 | `Make message` | Code | Code below |
| 3 | `Send to Slack` | Slack, Send a message | Channel: `#ops-automation`. Text: `{{ $json.text }}`. On Error: `Continue (using error output)` |
| 4 | `Send e-mail instead` | Send Email | To: your team. Subject: `{{ $('Make message').first().json.subject }}`. Text: `{{ $('Make message').first().json.text }}`. Retry On Fail: on |

Connect `Send e-mail instead` to the **Error** output of `Send to Slack`. Do not connect the **Success** output.

```javascript
const d = $input.first().json;
// A trigger error has the data in "trigger". Other errors have it in "execution".
const err = d.execution?.error ?? d.trigger?.error ?? {};
const name = d.workflow?.name ?? 'Unknown workflow';
const text = [
  `Workflow: ${name}`,
  `Node: ${d.execution?.lastNodeExecuted ?? 'trigger'}`,
  `Error: ${String(err.message ?? 'No message').slice(0, 500)}`,
  `Link: ${d.execution?.url ?? 'not available'}`,
].join('\n');
return [{ json: { subject: `n8n error: ${name}`, text } }];
```

The code reads two data structures. When a trigger cannot start, n8n sends no `execution` data.

### 4.2 Do a test

A manual execution does not start the error workflow. Use a production execution for this test.

1. Add the Slack bot to the channel.
2. Publish `OPS - Error handler`.
3. Make a temporary workflow with a **Schedule Trigger** (each minute) and a **Stop and Error** node.
4. In its settings, set **Error Workflow** to `OPS - Error handler`.
5. Publish the temporary workflow. Wait for one minute.
6. Make sure that the Slack message shows the workflow, the node, the error, and the link.
7. Change the Slack channel to a name that does not exist. Publish `OPS - Error handler` again.
8. Make sure that the e-mail arrives.
9. Set the correct channel. Publish `OPS - Error handler` again.
10. Unpublish the temporary workflow. Then delete it.

**Limit.** This workflow cannot tell you that n8n itself does not operate. Monitor the `/healthz` address of n8n with an external tool.

## 5. Workflow 2: license capacity check

Each Monday, this workflow counts the free Microsoft 365 licenses. It sends an e-mail to the purchasing team only when a license type is below the limit.

File: `2-license-check.json`

### 5.1 Build the workflow

| Step | Node name | Node type | Settings |
| --- | --- | --- | --- |
| 1 | `Every Monday` | Schedule Trigger | Custom (Cron): `43 7 * * 1` |
| 2 | `Config` | Edit Fields | `watchedSkus` (String): `SPE_E3, SPE_E5, POWER_BI_PRO`. `minimumFree` (Number): `10`. `mailTo` (String): your purchasing team |
| 3 | `Get licenses` | HTTP Request | GET `https://graph.microsoft.com/v1.0/subscribedSkus`. Authentication: Generic, OAuth2 API, `Graph - read only`. Retry On Fail: on |
| 4 | `Find low licenses` | Code | Code below |
| 5 | `Send e-mail` | Send Email | To: `{{ $('Config').first().json.mailTo }}`. Subject: `{{ $json.subject }}`. Text: `{{ $json.text }}` |

```javascript
const cfg = $('Config').first().json;
const skus = $input.first().json.value;
if (!Array.isArray(skus) || skus.length === 0) {
  throw new Error('Microsoft Graph returned no licenses. Examine the permissions.');
}
const lines = [];
for (const name of cfg.watchedSkus.split(',').map((s) => s.trim()).filter(Boolean)) {
  const sku = skus.find((s) => s.skuPartNumber === name);
  if (!sku) {
    lines.push(`${name}: the tenant does not have this license.`);
    continue;
  }
  const free = sku.prepaidUnits.enabled - sku.consumedUnits;
  if (sku.capabilityStatus !== 'Enabled' || free < cfg.minimumFree) {
    lines.push(`${name}: ${free} free of ${sku.prepaidUnits.enabled}. Status: ${sku.capabilityStatus}.`);
  }
}
// An empty list stops the workflow here. No e-mail is sent.
if (lines.length === 0) return [];
return [{ json: {
  subject: `Microsoft 365: ${lines.length} license type(s) below the limit`,
  text: `Limit: ${cfg.minimumFree} free licenses.\n\n${lines.join('\n')}`,
} }];
```

Three decisions in this workflow are important:

- **The list of licenses is fixed.** Free products can have a very large number of licenses. They are not useful in this report.
- **An empty API response is an error.** Without this check, a permission problem looks the same as “no low licenses”.
- **A missing license is in the report.** A subscription that ended is then visible.

### 5.2 Do a test

1. Execute `Get licenses` manually. Read the `skuPartNumber` values.
2. Write the values that you want to monitor in `watchedSkus`.
3. Set `mailTo` to your address. Set `minimumFree` to `100000`.
4. Execute the workflow. Make sure that the e-mail shows all the license types.
5. Set `minimumFree` to `-100000`. Execute the workflow. If all licenses are active, you must get no e-mail.
6. Set the correct values. Set the error workflow. Publish the workflow.

## 6. Workflow 3: Alertmanager to Jira

This workflow makes one Jira ticket for each active alert. If Alertmanager sends the same alert again, the workflow does not make a second ticket. When the alert ends, the workflow adds a comment to the ticket.

File: `3-alertmanager-to-jira.json`

![Diagram: Each active alert has one ticket (Alertmanager to Jira · 2 branches, 1 check at the end)](workflow-3-alertmanager-to-jira.png)

+ Alertmanager webhook
+ Read alerts
+ Is firing?
+ No open ticket
+ Create ticket
+ Save ticket
+ Get open ticket
+ Add comment
+ Set row to closed
+ Check result (highlighted)
+ Status 200: complete
+ Status 500: send the group again 🔴
+ Alertmanager webhook → Read alerts
+ Read alerts → Is firing?
+ Is firing? → No open ticket: yes
+ Is firing? → Get open ticket: no: resolved
+ No open ticket → Create ticket
+ Get open ticket → Add comment
+ Create ticket → Save ticket: one alert at a time
+ Add comment → Set row to closed
+ Save ticket → Check result
+ Set row to closed → Check result
+ Check result → Status 200: complete: all correct
+ Check result → Status 500: send the group again: an error

### 6.1 How the workflow prevents duplicates

Alertmanager gives each alert a `fingerprint`. The `alert_tickets` table connects each fingerprint to a Jira ticket.

1. The workflow makes one ticket. It saves the ticket number before it makes the next ticket.
2. If Jira does not accept a ticket or a comment, the workflow continues with the other alerts.
3. After the two branches, `Check result` compares all the alerts with the table. If an alert is not correct in the table, the workflow stops with an error.
4. n8n then sends status 500 to Alertmanager. Alertmanager sends the group again.
5. In the new execution, the workflow makes only the missing tickets and comments.

For this reason, the webhook does not send its response immediately. It sends the response when the last node is complete.

### 6.2 Build the start of the workflow

| Step | Node name | Node type | Settings |
| --- | --- | --- | --- |
| 1 | `Alertmanager webhook` | Webhook | POST. Path: `alertmanager-jira`. Authentication: Header Auth, `Alertmanager token`. Respond: `When Last Node Finishes`. Response Data: `No Response Body` |
| 2 | `Config` | Edit Fields | `jiraUrl`, `projectKey`, and `issueType` (String). **Include Other Input Fields**: on |
| 3 | `Read alerts` | Code | Code below |
| 4 | `Is firing?` | If | `{{ $json.status }}` is equal to `firing` |

```javascript
const cfg = $input.first().json;
const alerts = cfg.body?.alerts;
if (!Array.isArray(alerts)) throw new Error('The request has no "alerts" list.');
const oneLine = (s) => String(s ?? '').replace(/\s+/g, ' ').trim().slice(0, 2000);
const para = (s) => ({ type: 'paragraph', content: [{ type: 'text', text: s }] });

return alerts.map((a) => {
  if (!a.fingerprint) throw new Error('An alert has no fingerprint.');
  const alertName = oneLine(a.labels?.alertname) || 'Unnamed alert';
  const place = oneLine(a.labels?.instance ?? a.labels?.job);
  const details = [
    oneLine(a.annotations?.summary ?? a.annotations?.description) || 'No summary',
    `Severity: ${oneLine(a.labels?.severity) || 'not set'}`,
    `Start: ${a.startsAt}`,
    `Runbook: ${oneLine(a.annotations?.runbook_url) || 'not set'}`,
    `Source: ${oneLine(a.generatorURL) || 'not set'}`,
  ];
  return { json: {
    fingerprint: a.fingerprint,
    status: a.status, startsAt: a.startsAt,
    alertName,
    issue: { fields: {
      project: { key: cfg.projectKey },
      issuetype: { name: cfg.issueType },
      summary: `[Alert] ${alertName} ${place}`.trim().slice(0, 250),
      labels: ['alertmanager', `am-${a.fingerprint}`],
      description: { type: 'doc', version: 1, content: details.map(para) },
    } },
  } };
});
```

The Jira API version 3 accepts a description only in Atlassian Document Format. The `para` function makes this format.

### 6.3 Build the branch for active alerts

Connect these nodes to the **true** output of `Is firing?`.

| Step | Node name | Node type | Settings |
| --- | --- | --- | --- |
| 5 | `No open ticket` | Data table, If Row Does Not Exist | Table: `alert_tickets`. All conditions: `fingerprint` equals `{{ $json.fingerprint }}`, `starts_at` equals `{{ $json.startsAt }}`, `state` equals `open` |
| 6 | `One alert at a time` | Loop Over Items | Batch Size: 1 |
| 7 | `Create ticket` | HTTP Request | POST `{{ $('Config').first().json.jiraUrl }}/rest/api/3/issue`. Authentication: Predefined, Jira SW Cloud API. JSON body: `{{ JSON.stringify($json.issue) }}`. Batching: 5 items, 1000 ms. Retry On Fail: off. On Error: `Continue (using error output)` |
| 8 | `Save ticket` | Data table, Upsert | Table: `alert_tickets`. Condition: `fingerprint` equals `{{ $('One alert at a time').item.json.fingerprint }}`. Columns: see the list below. Retry On Fail: on |

Why does step 5 compare the start time? If Alertmanager does not send the resolved message, the old row stays `open`. The same alert can start again later. Its start time is then different, and the workflow makes a new ticket.

Make these connections:

- The **loop** output of `One alert at a time` goes to `Create ticket`. The **done** output has no connection.
- The **Success** output of `Create ticket` goes to `Save ticket`.
- The **Error** output of `Create ticket` goes back to `One alert at a time`. The loop then continues with the next alert.
- The output of `Save ticket` goes back to `One alert at a time`.

Set these columns in `Save ticket`:

- `fingerprint`: `{{ $('One alert at a time').item.json.fingerprint }}`
- `issue_key`: `{{ $json.key }}`
- `alert_name`: `{{ $('One alert at a time').item.json.alertName }}`
- `starts_at`: `{{ $('One alert at a time').item.json.startsAt }}`
- `state`: `open`

### 6.4 Build the branch for resolved alerts

Connect these nodes to the **false** output of `Is firing?`.

| Step | Node name | Node type | Settings |
| --- | --- | --- | --- |
| 9 | `Get open ticket` | Data table, Get | Table: `alert_tickets`. All conditions: `fingerprint` equals `{{ $json.fingerprint }}`, `state` equals `open`. Return All: on |
| 10 | `Add comment` | HTTP Request | POST `{{ $('Config').first().json.jiraUrl }}/rest/api/3/issue/{{ $json.issue_key }}/comment`. JSON body: code below. The other settings are the same as step 7 |
| 11 | `Set row to closed` | Data table, Update | Table: `alert_tickets`. Condition: `fingerprint` equals `{{ $('Get open ticket').item.json.fingerprint }}`. Column `state`: `closed`. Retry On Fail: on |

Use this expression for the JSON body of `Add comment`:

```javascript
{{ JSON.stringify({ body: { type: 'doc', version: 1, content: [
  { type: 'paragraph', content: [{ type: 'text',
    text: 'Alertmanager: the alert is resolved. Make sure that the service is OK. Then close this ticket.' }] }
] } }) }}
```

Connect the **Success** output of `Add comment` to `Set row to closed`. Do not connect the **Error** output. `Check result` finds these errors.

The workflow does not close the ticket. A person must first make sure that the service operates correctly.

### 6.5 Build the check at the end

Connect `Get all open rows` directly to the output of `Read alerts`. This is a second connection from the same output.

Put `Get all open rows` **below** all the other nodes on the canvas. n8n completes the top branch first. The check must be the last branch.

| Step | Node name | Node type | Settings |
| --- | --- | --- | --- |
| 12 | `Get all open rows` | Data table, Get | Table: `alert_tickets`. Condition: `state` equals `open`. Return All: on. In the **Settings** tab, set **Execute Once** and **Always Output Data** to on |
| 13 | `Check result` | Code | Code below |

```javascript
const rows = $input.all().map((i) => i.json);
const isOpen = (a) => rows.some((r) => r.fingerprint === a.fingerprint && (a.status !== 'firing' || r.starts_at === a.startsAt));
const alerts = $('Read alerts').all().map((i) => i.json);

// An active alert must have an open row with the same start time. A resolved alert must not have one.
const bad = alerts.filter((a) => (a.status === 'firing') !== isOpen(a));
if (bad.length > 0) {
  const names = bad.map((a) => `${a.alertName} (${a.fingerprint})`).join(', ');
  throw new Error(`Jira did not accept ${bad.length} of ${alerts.length} alerts: ${names}`);
}
return [{ json: { result: 'ok' } }];
```

To find the cause of an error, open the execution. Read the error output of `Create ticket` or `Add comment`.

### 6.6 Configure Alertmanager

⚠️ CAUTION: Keep the last route in this example. Without it, your default receiver does not get the critical and warning alerts. Your on-call messages can then stop.

1. Write the token, without the word `Bearer`, in the credentials file.
2. Put the `n8n-jira` route before your other routes.
3. Put the route with no matchers after your other routes.
4. Replace `default` with the name of your default receiver.

```yaml
route:
  receiver: default
  routes:
    - matchers: ['severity=~"critical|warning"']
      receiver: n8n-jira
      group_interval: 5m
      continue: true
    # Put your other routes here.
    - receiver: default   # The last route. It has no matchers.

receivers:
  - name: default
  - name: n8n-jira
    webhook_configs:
      - url: https://n8n.example.com/webhook/alertmanager-jira
        send_resolved: true
        http_config:
          authorization:
            type: Bearer
            credentials_file: /etc/alertmanager/secrets/n8n-token
```

If one of your other routes has `continue: true`, its alerts also go to the default receiver. If you do not want this, remove `continue: true` from the last of these routes.

The webhook keeps the connection open until the last node is complete. A group with 100 new alerts can use some minutes. For this address, set the timeout of your reverse proxy to 300 seconds or more.

Set `group_interval` of the `n8n-jira` route to `5m` or more. Alertmanager stops the request after this time and sends the group again.

### 6.7 Do a test

Use a Jira test project. The test address contains `webhook-test`. It operates only after you click **Listen for test event**.

```bash
cat > firing.json <<'EOF'
{"version":"4","status":"firing","alerts":[{"status":"firing",
"fingerprint":"a1b2c3d4e5f60718","startsAt":"2026-12-25T08:00:00Z",
"labels":{"alertname":"DiskAlmostFull","instance":"db01:9100","severity":"critical"},
"annotations":{"summary":"Disk \"data\" is 95% full"}}]}
EOF
sed 's/firing/resolved/g' firing.json > resolved.json

curl -i -X POST https://n8n.example.com/webhook-test/alertmanager-jira \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" --data @firing.json
```

1. Click **Listen for test event**. Send `firing.json`. Make sure that Jira shows one new ticket.
2. Click **Listen for test event** again. Send `firing.json` again. Make sure that there is no second ticket.
3. Click **Listen for test event** again. Send `resolved.json`. Make sure that the ticket has a new comment.
4. Click **Listen for test event** again. Send a request with an incorrect token. Make sure that the response status is 403.
5. Set the error workflow. Set an incorrect `projectKey`. Publish the workflow.
6. Send `firing.json` to the production address, `/webhook/alertmanager-jira`.
7. Make sure that the response status is 500 and that the error message arrives.
8. Set the correct `projectKey`. Publish the workflow again.
9. Send `firing.json` to the production address again. Make sure that the status is 200 and that Jira shows one new ticket.
10. Send `resolved.json` to the production address. This closes the row for the test alert.

**Limits**

- If n8n stops between `Create ticket` and `Save ticket`, or if Jira answers too late, a duplicate ticket is possible. Search for the label `am-FINGERPRINT` in Jira to find it.
- Two requests with the same alert at the same time can also make a duplicate. After a restart of Prometheus or Alertmanager, the start time of an active alert can change. The workflow then makes a second ticket.
- If Jira always rejects an alert, Alertmanager sends the group again and again. Each try sends one error message. Correct the cause immediately.
- Alertmanager possibly sends no resolved message if all the requests for a group are not successful. The same can occur if an alert stops and starts again between two messages. The workflow then makes a new ticket, and the old ticket gets no comment. Search for the label am-FINGERPRINT in Jira. Close the old ticket manually.
- If a person deletes a ticket in Jira, the workflow cannot add the comment. Set the `state` of its row to `closed` manually.
- An alert that starts and stops frequently makes many tickets. Correct this in Prometheus with `for` and `keep_firing_for`.
- The execution data can contain the request headers, and thus the Alertmanager token. Control the access to this workflow (see 9.2).

## 7. Workflow 4: offboarding with approval

The HR team sends a form. The security team approves the request. Then the workflow disables the Microsoft Entra account, revokes its sessions, and makes sure that the account is disabled.

File: `4-offboarding.json`

![Diagram: No approval, no change to the account (Offboarding · 2 decisions, 3 possible ends)](workflow-4-offboarding.png)

+ Offboarding request
+ Check request and user
+ Wait for approval: 24 h (highlighted)
+ Approved?
+ Disable account
+ Revoke sessions
+ Disabled?
+ Tell requester: done
+ Tell requester: not done
+ Stop with error 🔴
+ Offboarding request → Check request and user
+ Check request and user → Wait for approval: 24 h
+ Wait for approval: 24 h → Approved?
+ Approved? → Disable account: yes
+ Approved? → Tell requester: not done: no, or no answer
+ Disable account → Revoke sessions
+ Revoke sessions → Disabled?
+ Disabled? → Tell requester: done: yes
+ Disabled? → Stop with error: no

⚠️ CAUTION: Use only test accounts until all the tests in 7.5 are successful. This workflow stops the access of a person.

⚠️ CAUTION: Do not give the HR team the Project Editor role. A person with this role can remove the approval from the workflow.

### 7.1 Safety rules in this workflow

- A person must sign in to n8n to send the form. The address of the person must also be in the `allowedRequesters` list.
- The workflow does not accept protected accounts, other domains, or the account of the requester.
- If no person approves in 24 hours, the workflow does not change the account.
- A click on the e-mail link does not approve the request. The approver must sign in and send a form.
- The workflow reads the account again after the change. It does not use only the first API response.
- The `offboarding_log` table shows the state of each request: `waiting`, `approved`, `rejected`, `expired`, `disabled`, or `completed`.

### 7.2 Build the request and the checks

| Step | Node name | Node type | Settings |
| --- | --- | --- | --- |
| 1 | `Offboarding request` | n8n Form Trigger | Authentication: `n8n User Auth`. **Require Workflow Execute Permission**: off. Required fields: `employee` (Email) and `ticket` (Text) |
| 2 | `Config` | Edit Fields | `approverMail`, `allowedDomain`, `allowedRequesters`, and `protectedAccounts` (String). Put commas between the addresses in a list. **Include Other Input Fields**: on |
| 3 | `Check request` | Code | First code below |
| 4 | `Get user` | HTTP Request | GET, address below. OAuth2 API, `Graph - offboarding`. Retry On Fail: on |
| 5 | `Check user` | Code | Second code below |
| 6 | `Log request` | Data table, Insert | Table: `offboarding_log`. Columns: see the list below |

Why is **Require Workflow Execute Permission** off? In the standard project roles, each person who can execute a workflow can also change it. The `allowedRequesters` list controls the access without this risk.

Write this text in the form description: “If you do not get an e-mail in 25 hours, the account is possibly still active. Speak to the IT team.” The form cannot show an error that occurs after a person sends it.

The address for `Get user`:

```text
https://graph.microsoft.com/v1.0/users/{{ encodeURIComponent($json.employee) }}?$select=id,displayName,userPrincipalName,accountEnabled,onPremisesSyncEnabled
```

The code for `Check request`:

```javascript
const f = $input.first().json;
const employee = String(f.employee ?? '').trim().toLowerCase();
const ticket = String(f.ticket ?? '').trim().toUpperCase();
const requester = f.user?.email;
const list = (s) => s.toLowerCase().split(',').map((x) => x.trim());

if (!/^[a-z0-9._'-]+@[a-z0-9.-]+$/.test(employee)) throw new Error('The sign-in name is not correct.');
if (employee.split('@')[1] !== f.allowedDomain) throw new Error('The domain is not permitted.');
if (!/^HR-\d+$/.test(ticket)) throw new Error('The HR ticket number is not correct.');
if (!requester) throw new Error('The form output has no requester e-mail address.');
if (!list(f.allowedRequesters).includes(requester.toLowerCase())) {
  throw new Error('This person cannot send requests.');
}
if (list(f.protectedAccounts).includes(employee)) throw new Error('This account is protected. Use the manual procedure.');
if (employee === requester.toLowerCase()) throw new Error('A requester cannot offboard their own account.');
return [{ json: { employee, ticket, requester } }];
```

The form adds the data of the signed-in user to its output. In your test, find the field that contains the e-mail address. If its name is not `user.email`, change the line `const requester`.

The code for `Check user`:

```javascript
const u = $input.first().json;
const req = $('Check request').first().json;
if (!u.id) throw new Error('Microsoft Graph did not find the user.');
if (u.onPremisesSyncEnabled) {
  throw new Error(`${req.employee} comes from Active Directory. Disable the account there.`);
}
return [{ json: { ...req, id: u.id, displayName: u.displayName } }];
```

If an account comes from Active Directory, you must disable it in Active Directory. The next synchronization can cancel a change that you make only in Microsoft Entra.

The columns for `Log request`:

- `execution_id`: `{{ $execution.id }}`
- `employee`: `{{ $json.employee }}`
- `ticket`: `{{ $json.ticket }}`
- `requester`: `{{ $json.requester }}`
- `result`: `waiting`

### 7.3 Build the approval

| Step | Node name | Node type | Settings |
| --- | --- | --- | --- |
| 7 | `Ask for approval` | Send Email | To: `{{ $('Config').first().json.approverMail }}`. Subject and text below |
| 8 | `Wait for approval` | Wait | Resume: `On Form Submitted`. Authentication: Basic Auth, `Approval form`. Required fields: `decision` (Dropdown: `Approve`, `Reject`) and `approver` (Text). Put the employee and the ticket in the form description. **Limit Wait Time**: 24 hours |
| 9 | `Read decision` | Code | Code below |
| 10 | `Log decision` | Data table, Update | Table: `offboarding_log`. Condition: `execution_id` equals `{{ $execution.id }}`. Columns: `approver` is `{{ $json.approver }}`, `result` is `{{ $json.result }}` |
| 11 | `Is approved?` | If | `{{ $('Read decision').first().json.result }}` is equal to `approved` |

The subject and the text for `Ask for approval`:

```text
Approval necessary: offboarding of {{ $('Check user').first().json.displayName }}

Employee: {{ $('Check user').first().json.displayName }} ({{ $('Check user').first().json.employee }})
HR ticket: {{ $('Check user').first().json.ticket }}
Requester: {{ $('Check user').first().json.requester }}

Approve or reject in 24 hours:
{{ $execution.resumeFormUrl }}
```

The code for `Read decision`:

```javascript
const r = $input.first().json;
// The names of the form fields can be different in your version. Read the two names.
const decision = r.decision ?? r.Decision;
const approver = r.approver ?? r['Your name'] ?? 'none';
if (r.submittedAt && !decision) throw new Error('The form has no decision. Examine the field names.');

// If the time limit ends, the form data is not there. The result is then "expired".
let result = 'expired';
if (decision === 'Approve') result = 'approved';
if (decision === 'Reject') result = 'rejected';
return [{ json: { result, approver } }];
```

### 7.4 Build the change and the check

Connect steps 12 to 19 to the **true** output of `Is approved?`. For each data table node in steps 10, 13, and 18, set Retry On Fail to on. For each Graph request, use `Graph - offboarding` and set **Retry On Fail** to on.

| Step | Node name | Node type | Settings |
| --- | --- | --- | --- |
| 12 | `Disable account` | HTTP Request | PATCH, user address below. JSON body: `{ "accountEnabled": false }` |
| 13 | `Log account change` | Data table, Update | The same table and condition as step 10. Column `result`: `disabled` |
| 14 | `Revoke sessions` | HTTP Request | POST, user address below and `/revokeSignInSessions` |
| 15 | `Wait 30 seconds` | Wait | After Time Interval: 30 seconds |
| 16 | `Read account state` | HTTP Request | GET, user address below and `?$select=accountEnabled` |
| 17 | `Is disabled?` | If | Boolean: `{{ $json.accountEnabled }}` is false |
| 18 | `Log completion` | Data table, Update | Output **true**. The same table and condition as step 10. Column `result`: `completed` |
| 19 | `Tell requester: done` | Send Email | To: `{{ $('Check user').first().json.requester }}`. Text below |
| 20 | `Stop with error` | Stop and Error | Output **false** of step 17. Message: `The account {{ $('Check user').first().json.employee }} is not disabled. Disable it manually now.` |
| 21 | `Tell requester: not done` | Send Email | Output **false** of step 11. The same **To** address as step 19. Text below |

The subject and the text for step 19:

```text
Offboarding completed: {{ $('Check user').first().json.displayName }}

The account {{ $('Check user').first().json.employee }} is disabled and its sessions are revoked.
HR ticket: {{ $('Check user').first().json.ticket }}
```

The subject and the text for step 21:

```text
Offboarding NOT done: {{ $('Check user').first().json.displayName }}

The request is {{ $('Read decision').first().json.result }}. The account {{ $('Check user').first().json.employee }} is not changed.
HR ticket: {{ $('Check user').first().json.ticket }}
```

The user address for steps 12, 14, and 16:

```text
https://graph.microsoft.com/v1.0/users/{{ $('Check user').first().json.id }}
```

Use the user `id`, not the sign-in name. A different person can get the same sign-in name while the workflow waits.

### 7.5 Do a test

1. Make one test account in Microsoft Entra.
2. Set `approverMail` to your address. Add your address to `allowedRequesters`.
3. Set the error workflow. Publish the workflow.
4. Do the tests in the table with the production form.

| Test | Correct result |
| --- | --- |
| Send the form for the test account. Approve the request. | The account is disabled. The log shows `completed`. |
| Enable the account. Send the form again. Reject the request. | The account is active. The log shows `rejected`. |
| Send the form for a protected account. | The operations Slack channel shows an error message. No approval e-mail is sent. |
| Remove your address from `allowedRequesters`. Publish the workflow. Send the form. | The operations Slack channel shows an error message. No approval e-mail is sent. |
| Add your address again. Publish the workflow. Send the form. Open the approval link without the password. | You cannot see the form. |
| Start n8n again while the request waits. Then approve the request. | The workflow continues correctly. |
| Enable the account. Set the limit to 2 minutes. Publish the workflow. Send the form. Do not answer. | The account is active. The log shows `expired`. |

After the tests, set the limit to 24 hours. Set the correct addresses in `Config`. Publish the workflow again.

**Limits**

- `revokeSignInSessions` stops new access tokens. An access token that exists can stay valid for approximately one hour.
- If the log shows `disabled` and not `completed`, a step after the change had an error. Revoke the sessions manually. Then tell the requester.
- Do not use this workflow for administrator accounts. Add these accounts to `protectedAccounts`.
- The security team shares one password for the approval form. The approver name is thus not proof of identity. If your audit rules must have this proof, use an approval step in your ticket system.
- The workflow does not remove licenses, group memberships, devices, or accounts in other systems. Add these steps only after you make a decision about the mailbox data.

If the workflow refuses a request, only the operations team gets a message. The operations team must tell the requester.

## 8. Workflow 5: inactive guest report

On the first day of each month, this workflow finds guest accounts with no sign-in in the last 90 days. It sends a CSV file to the owners. It does not disable or delete accounts.

File: `5-inactive-guests.json`

The tenant must have a Microsoft Entra ID P1 or P2 license. Without it, Microsoft Graph does not give sign-in data.

### 8.1 Build the workflow

| Step | Node name | Node type | Settings |
| --- | --- | --- | --- |
| 1 | `First day of month` | Schedule Trigger | Custom (Cron): `17 5 1 * *` |
| 2 | `Config` | Edit Fields | `inactiveDays` (Number): `90`. `mailTo` (String): the owners |
| 3 | `Get guests` | HTTP Request | GET, address below. OAuth2 API, `Graph - read only`. Retry On Fail: on. Pagination: see 8.2 |
| 4 | `Find inactive guests` | Code | Code below |
| 5 | `Make CSV file` | Convert to File, Convert to CSV | Output field: `data`. File name: `inactive-guests-{{ $now.toFormat('yyyy-MM') }}.csv` |
| 6 | `Send report` | Send Email | To: `{{ $('Config').first().json.mailTo }}`. Attachments: `data`. Subject and text below |

The subject and the text for `Send report`:

```text
Inactive guest accounts: {{ $('Find inactive guests').all().length }}

The attached file shows guest accounts with no sign-in in the last {{ $('Config').first().json.inactiveDays }} days.
Examine each account. Then disable the accounts that are not necessary.
```

Put the full address in the **URL** field. Do not use **Send Query Parameters**. The address of the next page already contains the parameters, and n8n can send them two times.

```text
https://graph.microsoft.com/v1.0/users?$filter=userType eq 'Guest'&$select=id,displayName,mail,accountEnabled,createdDateTime,signInActivity&$top=100
```

### 8.2 Set the pagination

Microsoft Graph sends the accounts in pages. In `Get guests`, click **Add option**. Select **Pagination**.

| Field | Value |
| --- | --- |
| Pagination Mode | `Response Contains Next URL` |
| Next URL | `{{ $response.body['@odata.nextLink'] }}` |
| Pagination Complete When | `Other` |
| Complete Expression | `{{ !$response.body['@odata.nextLink'] }}` |
| Limit Pages Fetched | On, 200 pages |
| Interval Between Requests | 500 ms |

The limit prevents an endless loop. But a limit can also hide accounts, and the report then looks complete. For this reason, the code examines the last page. If more pages are available, the workflow stops with an error.

### 8.3 Add the code

```javascript
const cfg = $('Config').first().json;
const pages = $input.all().map((i) => i.json);
if (pages.some((p) => !Array.isArray(p.value))) throw new Error('A page has no "value" list.');
if (pages.at(-1)['@odata.nextLink']) throw new Error('The page limit stopped the download. The list is not complete.');

const limit = Date.now() - cfg.inactiveDays * 24 * 60 * 60 * 1000;
// Put a quote before characters that a spreadsheet reads as a formula.
const safe = (v) => String(v ?? '').replace(/^[=+\-@\t\r]/, "'$&");

const rows = [];
for (const g of pages.flatMap((p) => p.value)) {
  const s = g.signInActivity ?? {};
  // Old accounts can have no "successful" date. Then use the dates of the sign-in attempts.
  const dates = [s.lastSuccessfulSignInDateTime ?? null];
  if (!dates[0]) dates.push(s.lastSignInDateTime, s.lastNonInteractiveSignInDateTime);
  const last = Math.max(0, ...dates.filter(Boolean).map((d) => Date.parse(d)));
  // If there is no sign-in, use the date when the account was made.
  if ((last || Date.parse(g.createdDateTime)) >= limit) continue;
  rows.push({ json: {
    name: safe(g.displayName),
    mail: safe(g.mail),
    enabled: g.accountEnabled,
    created: g.createdDateTime,
    lastSignIn: last ? new Date(last).toISOString() : 'never',
    id: g.id,
  } });
}
return rows;
```

Three details prevent incorrect results:

- **Failed attempts are not activity.** `lastSignInDateTime` includes attempts that failed. The code uses `lastSuccessfulSignInDateTime` first.
- **Old data is not complete.** Microsoft records the successful date only since December 2023. For older accounts, the code uses the date of the last attempt.
- **Names are external data.** A guest can have a name that starts with `=`. A spreadsheet can read this name as a formula.

### 8.4 Do a test

1. Set `mailTo` to your address. Execute the workflow manually.
2. Compare five rows with the sign-in data in the Microsoft Entra admin center.
3. Set **Limit Pages Fetched** to 1 page and `$top` to 1. Execute the workflow.
4. Make sure that the workflow stops with the message about the page limit. You must have two guests or more.
5. Set the correct values. Set the error workflow. Publish the workflow.

If there are no inactive guests, the workflow sends no e-mail. Tell this to the owners. They must examine each account before they disable it.

## 9. Release and operate the workflows

### 9.1 Before you publish

n8n automatically saves your changes as a draft. **Publish** makes the draft the production version. Do these checks before each publication.

- [ ] All the tests in the workflow section are successful.
- [ ] **Error Workflow** is set to `OPS - Error handler`.
- [ ] No node or code contains a secret.
- [ ] Each webhook and form has authentication.
- [ ] The addresses, tables, and mailboxes are the production ones.
- [ ] Only the necessary persons can edit the workflow and use its credentials.
- [ ] A second administrator examined the change.

### 9.2 Control the stored data

n8n keeps the data of executions. In workflows 4 and 5, this includes personal data. In workflow 3, it can include the Alertmanager token.

1. Set `EXECUTIONS_DATA_PRUNE` to `true`.
2. Set `EXECUTIONS_DATA_MAX_AGE` to the number of hours that your data policy permits.
3. Give access to workflows 3, 4, and 5 only to the persons who operate them.
4. Do not set a workflow timeout that is less than 24 hours in workflow 4.
5. Delete old rows in `offboarding_log` as your data policy tells you.

### 9.3 Make a backup

A backup must have three parts: the database, the encryption key, and the `.n8n` volume. Workflow files alone are not a full backup.

Use this command to keep the workflows in a version control system. The files do not contain the secrets of the credentials.

```bash
docker exec -u node n8n n8n export:workflow --backup --output=/home/node/.n8n/workflow-backup/
```

⚠️ CAUTION: Disconnect the test instance from production services before you restore a backup. If you do not, its schedules can send real messages and change real accounts.

Restore the backup on the test instance two times each year.

### 9.4 Install a new version

⚠️ CAUTION: Make a full backup before the upgrade. You cannot go back from n8n 3.x to 2.x.

1. If you use n8n 1.x, install the latest 2.x version first. There is no direct path to 3.x.
2. In n8n 2.x, open **Settings** > **Migration Report**. Correct each problem.
3. Read the list of breaking changes for the new version.
4. Make a full backup.
5. Install the new version on the test instance. Do the tests again.
6. Install the new version on the production instance.

## 10. Find and correct problems

| Symptom | Possible cause | Correction |
| --- | --- | --- |
| The workflow is successful, but the last nodes did not start. | A node sent no items. | Open the execution. Find the first node with no output. |
| The production webhook gives status 404. | The workflow is not published, or the address contains `webhook-test`. | Publish the workflow. Use the production address. |
| Webhook addresses contain `localhost`. | `WEBHOOK_URL` is not set. | Set the variable. Start n8n again. |
| The error workflow did not start. | The execution was manual, or the error handler is not published. | Do the test with a production execution. |
| Microsoft Graph gives status 403. | A permission or the administrator consent is missing. | Add the permission. Give consent. Connect the credential again. |
| An expression shows an error about paired items. | n8n cannot connect the item to an item of the earlier node. | If there is only one item, use `.first()`. |
| A Code node stops after 60 seconds. | The task is too large for the default limit. | Divide the data. If this is not possible, increase `N8N_RUNNERS_TASK_TIMEOUT`. |
| The old behavior continues after a change. | The change is only in the draft. | Publish the workflow. |

## 11. Sources

- n8n: [version 3 announcement](https://community.n8n.io/t/n8n-version-3-is-now-stable/333164), [version 3.0 breaking changes](https://docs.n8n.io/changelog/v30-breaking-changes), [version 2.0 breaking changes](https://docs.n8n.io/changelog/v20-breaking-changes.md)
- n8n: [error workflows](https://docs.n8n.io/build/flow-logic/handle-errors-gracefully), [Error Trigger](https://docs.n8n.io/integrations/builtin/core-nodes/n8n-nodes-base.errortrigger/), [Form Trigger](https://docs.n8n.io/integrations/builtin/core-nodes/n8n-nodes-base.formtrigger), [Wait](https://docs.n8n.io/integrations/builtin/core-nodes/n8n-nodes-base.wait), [Data table rows](https://docs.n8n.io/integrations/builtin/core-nodes/n8n-nodes-base.datatable/rows), [pagination](https://docs.n8n.io/build/code-in-n8n/cookbook/http-request-node/pagination/)
- Microsoft Graph: [update user](https://learn.microsoft.com/en-us/graph/api/user-update), [revoke sessions](https://learn.microsoft.com/graph/api/user-revokesigninsessions), [list licenses](https://learn.microsoft.com/graph/api/subscribedsku-list), [sign-in activity](https://learn.microsoft.com/en-us/graph/api/resources/signinactivity)
- Prometheus: [Alertmanager configuration](https://prometheus.io/docs/alerting/latest/configuration/)
- Atlassian: [Jira issues API](https://developer.atlassian.com/cloud/jira/platform/rest/v3/api-group-issues)
