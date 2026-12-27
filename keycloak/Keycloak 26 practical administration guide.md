# Keycloak 26 practical administration guide

25 Dec 2026 · @Den

This guide shows how to connect applications to Keycloak 26 safely, and how to operate Keycloak. You do each scenario with curl. Thus you see each request that a browser, a backend, an API or a mobile application sends.

## Contents

- [How to use this guide](#how-to-use-this-guide)
  - [Language and safety words](#language-and-safety-words)
  - [Keycloak version](#keycloak-version)
- [Set up the playground](#set-up-the-playground)
  - [Before you start](#before-you-start)
  - [Files of the lab kit](#files-of-the-lab-kit)
  - [Start the playground](#start-the-playground)
  - [Users in the lab](#users-in-the-lab)
  - [Two URLs, one issuer](#two-urls-one-issuer)
  - [Pitfalls of this playground](#pitfalls-of-this-playground)
- [Select the correct flow](#select-the-correct-flow)
  - [Three tokens, three receivers](#three-tokens-three-receivers)
- [Scenario 1: browser application or mobile application](#scenario-1-browser-application-or-mobile-application)
  - [Configuration](#configuration)
  - [Do it with curl](#do-it-with-curl)
  - [A short form for the subsequent scenarios](#a-short-form-for-the-subsequent-scenarios)
  - [Connect the application](#connect-the-application)
  - [Pitfalls](#pitfalls)
- [Scenario 2: web application with a backend (BFF)](#scenario-2-web-application-with-a-backend-bff)
  - [Configuration](#configuration-1)
  - [Do it with curl](#do-it-with-curl-1)
  - [Connect the application](#connect-the-application-1)
  - [Pitfalls](#pitfalls-1)
- [Scenario 3: protect an API](#scenario-3-protect-an-api)
  - [Configuration](#configuration-2)
  - [Do it with curl](#do-it-with-curl-2)
  - [Connect the application](#connect-the-application-2)
  - [Pitfalls](#pitfalls-2)
- [Scenario 4: service without a user](#scenario-4-service-without-a-user)
  - [Configuration](#configuration-3)
  - [Do it with curl](#do-it-with-curl-3)
  - [Connect the application](#connect-the-application-3)
  - [Pitfalls](#pitfalls-3)
- [Scenario 5: call a downstream API for the user](#scenario-5-call-a-downstream-api-for-the-user)
  - [Configuration](#configuration-4)
  - [Do it with curl](#do-it-with-curl-4)
  - [Connect the application](#connect-the-application-4)
  - [Pitfalls](#pitfalls-4)
- [Scenario 6: command-line tool or device](#scenario-6-command-line-tool-or-device)
  - [Configuration](#configuration-5)
  - [Do it with curl](#do-it-with-curl-5)
  - [Connect the application](#connect-the-application-5)
  - [Pitfalls](#pitfalls-5)
- [Scenario 7: MFA for important operations (step-up)](#scenario-7-mfa-for-important-operations-step-up)
  - [Configuration](#configuration-6)
  - [Do it with curl](#do-it-with-curl-6)
  - [Connect the application](#connect-the-application-6)
  - [Pitfalls](#pitfalls-6)
- [Scenario 8: login through an external identity provider](#scenario-8-login-through-an-external-identity-provider)
  - [Configuration](#configuration-7)
  - [Do it with curl](#do-it-with-curl-7)
  - [Connect a real identity provider](#connect-a-real-identity-provider)
  - [Pitfalls](#pitfalls-7)
- [Scenario 9: tokens that a thief cannot use (DPoP)](#scenario-9-tokens-that-a-thief-cannot-use-dpop)
  - [Configuration](#configuration-8)
  - [Do it with curl](#do-it-with-curl-8)
  - [Connect the application](#connect-the-application-7)
  - [Pitfalls](#pitfalls-8)
- [Sessions, logout and revocation](#sessions-logout-and-revocation)
  - [Recommended times](#recommended-times)
  - [Log out correctly](#log-out-correctly)
  - [Stop the access of a user immediately](#stop-the-access-of-a-user-immediately)
  - [Tell the applications about a logout](#tell-the-applications-about-a-logout)
- [Administration as code](#administration-as-code)
  - [Select a tool](#select-a-tool)
  - [Use the Admin REST API with a small set of rights](#use-the-admin-rest-api-with-a-small-set-of-rights)
  - [Example: add a client with kcadm](#example-add-a-client-with-kcadm)
  - [Export your changes](#export-your-changes)
  - [Rotate the signing key without an interruption](#rotate-the-signing-key-without-an-interruption)
- [Troubleshooting](#troubleshooting)
  - [The procedure](#the-procedure)
  - [Error messages and corrections](#error-messages-and-corrections)
- [Pitfalls that apply to all scenarios](#pitfalls-that-apply-to-all-scenarios)
  - [Security](#security)
  - [Maintenance](#maintenance)
  - [Practical use](#practical-use)
- [From playground to production](#from-playground-to-production)
  - [Make an image](#make-an-image)
  - [Runtime configuration behind a reverse proxy](#runtime-configuration-behind-a-reverse-proxy)
  - [Make the first administrator](#make-the-first-administrator)
  - [Checklist before the first user](#checklist-before-the-first-user)
  - [If you lose administrator access](#if-you-lose-administrator-access)
- [Test status and sources](#test-status-and-sources)
- [Lab files](#lab-files)
  - [compose.yaml](#composeyaml)
  - [compose.apps.yaml](#composeappsyaml)
  - [setup.sh](#setupsh)
  - [.gitignore](#gitignore)
  - [bff/alpha.yaml](#bffalphayaml)
  - [api/Dockerfile](#apidockerfile)
  - [api/requirements.txt](#apirequirementstxt)
  - [data/keycloak/partner-realm.json](#datakeycloakpartner-realmjson)
  - [lab.sh](#labsh)
  - [api/app.py](#apiapppy)
  - [data/keycloak/logistics-realm.json](#datakeycloaklogistics-realmjson)

## How to use this guide

Do the section “Set up the playground” first. Then you can do the scenarios in any sequence.

The guide is for administrators, developers and security engineers. You must know HTTP, Docker Compose and the shell. You do not have to be an expert in OAuth 2.0 or OpenID Connect (OIDC).

Each scenario has the same parts:

- **Use case:** the business problem.
- **Configuration:** the client settings that are important.
- **Do it with curl:** the requests, in the correct sequence, with the result.
- **Connect the application:** the configuration or the code for a real application.
- **Pitfalls:** the errors that occur frequently, and how to prevent them.

### Language and safety words

The text obeys the rules of ASD-STE100 Simplified Technical English. Product names, protocol names, user interface labels and error messages are technical names. These technical verbs have their usual computer meaning: authenticate, block, click, decode, deploy, disable, encrypt, exchange, export, import, lock, log in, log out, publish, redirect, refresh, register, revoke, rotate, run, sign, simulate, synchronize, terminate, unlock, update, upgrade, validate.

| Word | Meaning |
| --- | --- |
| **WARNING** | A security risk. An attacker can get access if you do not obey the instruction. |
| **CAUTION** | A risk of data loss or of a service interruption. |
| **NOTE** | Data that helps you. |

### Keycloak version

**WARNING:** Use Keycloak 26.8.4 or later for all systems that are not on your computer. Your compose file uses 26.8.3. Version 26.8.4 (21 December 2026) contains [18 security corrections](https://www.keycloak.org/2026/12/keycloak-2684-released). Some of them are important for Scenario 7. For example, a user can skip the OTP setup (CVE-2026-133221).

## Set up the playground

The playground simulates a transport company, Acme Logistics. It has one Keycloak container, two APIs and one backend-for-frontend (BFF) with a Redis session store.

![Diagram: The browser and the containers use different URLs for one issuer (lab containers and their URLs)](images/two-urls-one-issuer.png)

+ Docker network · internal URL · internal URL
  + bff (oauth2-proxy) · http://localhost:4180 · Keeps the tokens
  + keycloak (highlighted) · https://localhost:18443 · http://keycloak:8080
  + shipment-api · http://localhost:19001 · Validates tokens
  + billing-api · http://localhost:19002
+ Your computer: browser, curl · All ports are open only on 127.0.0.1
+ Your computer: browser, curl → keycloak: public URL
+ Your computer: browser, curl → bff (oauth2-proxy)
+ Your computer: browser, curl → shipment-api
+ bff (oauth2-proxy) → keycloak
+ shipment-api → keycloak
+ bff (oauth2-proxy) → shipment-api
+ shipment-api → billing-api

### Before you start

Make sure that your computer has these tools:

- Docker with Compose 2.20 or later
- bash, curl, OpenSSL 3 and jq 1.7 or later. On Windows, use WSL 2.

### Files of the lab kit

The lab kit is a folder. Its file `compose.yaml` is your compose file without changes. Unzip the file keycloak-lab.zip. If you do not have it, make the folder from the tab “Lab files”.

| File | Function |
| --- | --- |
| `compose.yaml` | Keycloak 26.8.3 in development mode |
| `compose.apps.yaml` | Health check, two sample APIs, the BFF and Redis |
| `setup.sh` | Makes a lab certificate authority (CA), the server certificate and `.env` |
| `lab.sh` | Shell functions that do the work of a browser and of an application |
| `data/keycloak/logistics-realm.json` | The realm `logistics` with all clients, roles and users |
| `data/keycloak/partner-realm.json` | The realm `partner`. It simulates an external identity provider. |
| `api/` | Sample API in Python. It validates tokens. |
| `bff/alpha.yaml` | Configuration of oauth2-proxy, the BFF |

### Start the playground

1. Go to the folder of the lab kit.
2. If your shell is not bash, start bash. On macOS, the default shell is zsh:

```bash
bash
```

3. Make the certificates. Then start the containers:

```bash
bash setup.sh
docker compose up -d --build --wait
```

4. Load the helper functions. In each new terminal, do steps 1, 2 and 4 again:

```bash
source ./lab.sh
```

5. Make sure that Keycloak gives its configuration document:

```bash
curl -sS $KC/realms/$REALM/.well-known/openid-configuration | jq '{issuer, authorization_endpoint, token_endpoint}'
```

6. Log in with the Admin CLI (`kcadm`). It operates in the container:

```bash
kcadm config credentials --server http://localhost:8080 --realm master --user admin --password pass
```

**NOTE:** This login stops after 30 minutes without use, and when you make a new container. If `kcadm` gives a session error or a login error, do step 6 again.

The Admin Console is at `https://localhost:18443/admin/`. Your browser shows a certificate warning, because it does not know the lab CA. You can add `pki/ca.crt` to the browser, but remove it when you complete the lab.

### Users in the lab

| User | Password | Roles |
| --- | --- | --- |
| `anna` | `Lab-Passw0rd-anna` | `shipment-dispatcher`, `invoice-reader` |
| `viktor` | `Lab-Passw0rd-viktor` | `shipment-viewer` |
| `omar` | `Lab-Passw0rd-omar` | `invoice-approver`, `shipment-viewer`. He has an OTP device. |
| `pia` | `Lab-Passw0rd-pia` | User of the realm `partner` |

### Two URLs, one issuer

Most container problems with Keycloak have the same cause: the browser and the containers must use different URLs. In a container, `localhost` is the container itself. It is not your computer.

Your compose file has the correct solution. The option `--hostname` sets one public URL. The option `--hostname-backchannel-dynamic=true` lets containers use an internal URL. Compare the two documents:

```bash
for base in https://localhost:18443 http://localhost:18080; do
  curl -sS $base/realms/$REALM/.well-known/openid-configuration | jq -c '{issuer, authorization_endpoint, token_endpoint, jwks_uri}'
done
```

| Value | From the public URL | From the internal URL `http://keycloak:8080` |
| --- | --- | --- |
| `issuer` | `https://localhost:18443/realms/logistics` | The same |
| `authorization_endpoint` | `https://localhost:18443/…/auth` | The same, because a browser uses it |
| `token_endpoint`, `jwks_uri` | `https://localhost:18443/…` | `http://keycloak:8080/…` |

Obey these three rules for each application:

- The browser gets the public URL.
- The backend sends token requests and key requests to the internal URL.
- The application compares the claim `iss` with the public URL. Do not disable the issuer validation to correct a connection problem.

### Pitfalls of this playground

| Symptom or risk | Cause | What to do |
| --- | --- | --- |
| Keycloak stops at the start and cannot read `server.key` | The container user has the user ID 1000. OpenSSL makes the key with the mode 600. | `setup.sh` sets the mode 644 for the key that it makes. Use this mode only in a lab. |
| Your changes from the Admin Console disappear | The database is in the container. The command `docker compose down` deletes it. | Export the changes. Refer to “Administration as code”. |
| You changed the realm file, but Keycloak does not show the change | `--import-realm` does not change a realm that is in the database. | Run `docker compose down`, then `docker compose up -d --wait`. |
| A new `KC_BOOTSTRAP_ADMIN_PASSWORD` has no effect | Keycloak uses this value only when it makes the first administrator. | Change the password in the realm `master`. |
| The realm does not import | The file name must be `<realm>-realm.json`. | Change the file name. |
| `start-dev` in production | Development mode has unsafe default values. | Use `start`. Refer to “From playground to production”. |

**CAUTION:** Do not use the attribute `CreateDefaultClientScopes` in a production realm. It is in the Keycloak source code, but it is not in the documentation, thus an upgrade can remove it. In the lab, it adds the built-in client scopes to a realm file that has its own client scopes.

## Select the correct flow

The type of the application gives you the flow. Find your application in the table, then go to the scenario.

| Application | Flow | Client type | Scenario |
| --- | --- | --- | --- |
| Browser application (SPA) that calls an API directly | Authorization code with PKCE | Public | 1 |
| Mobile or desktop application | Authorization code with PKCE in the system browser | Public | 1 |
| Web application with a backend, or an SPA with a BFF | Authorization code with PKCE | Confidential | 2 |
| API | No login. It validates access tokens. | Confidential, with all flows off | 3 |
| Scheduled job or service without a user | Client credentials with a signed JWT | Confidential | 4 |
| API that calls a different API for the user | Standard token exchange | Confidential | 5 |
| Command-line tool or device without a browser | Device authorization | Public | 6 |

**WARNING:** Do not use these two flows for new applications:

- **Direct access grants** (the password grant). The application gets the password of the user, and MFA is difficult or impossible.
- **Implicit flow.** The access token is in the URL. It goes into the browser history and into logs.

### Three tokens, three receivers

| Token | Receiver | Use it for | Do not |
| --- | --- | --- | --- |
| ID token | The client (`aud` = client ID) | To know who logged in | Send it to an API |
| Access token | The API (`aud` = API) | To call the API | Read it in the client to make security decisions |
| Refresh token | Keycloak | To get new tokens | Send it to an API, or write it to a log |

A token is signed, but it is not encrypted. Each person who has the token can read it. Thus, do not put secret data into claims.

## Scenario 1: browser application or mobile application

**Use case:** Dispatchers use a single-page application (SPA) and a mobile application. The two applications call the shipment API directly. They cannot keep a secret, because the user has the program code.

### Configuration

The client `shipment-spa` in the realm file has these important settings:

```json
{
  "clientId": "shipment-spa",
  "publicClient": true,
  "standardFlowEnabled": true,
  "directAccessGrantsEnabled": false,
  "fullScopeAllowed": false,
  "redirectUris": ["http://localhost:5173/callback"],
  "webOrigins": ["http://localhost:5173"],
  "attributes": { "pkce.code.challenge.method": "S256" }
}
```

| Setting | Why |
| --- | --- |
| `publicClient: true` | The application has no secret. PKCE protects the code. |
| `pkce.code.challenge.method: S256` | Keycloak rejects a login request without PKCE. |
| `redirectUris` without a wildcard | Keycloak sends the code only to this address. |
| `webOrigins` | The browser can call the token endpoint from this origin (CORS). |
| `fullScopeAllowed: false` | The token contains only the roles that this client must have. |

### Do it with curl

1. The application makes the PKCE pair, `state` and `nonce`:

```bash
CB=http://localhost:5173/callback
VERIFIER=$(openssl rand 32 | openssl base64 -A | tr '+/' '-_' | tr -d '=')
CHALLENGE=$(printf '%s' "$VERIFIER" | openssl dgst -sha256 -binary | openssl base64 -A | tr '+/' '-_' | tr -d '=')
STATE=$(openssl rand -hex 16); NONCE=$(openssl rand -hex 16)
```

The application keeps `VERIFIER`. The browser sends only its SHA-256 hash.

2. The browser opens the login page. Keycloak sets the cookies of the login session:

```bash
JAR=$(mktemp)
curl -sS -c $JAR -o login.html -w 'HTTP %{http_code}\n' -G $OIDC/auth \
  -d response_type=code -d client_id=shipment-spa \
  --data-urlencode "scope=openid" --data-urlencode redirect_uri=$CB \
  -d state=$STATE -d nonce=$NONCE \
  -d code_challenge=$CHALLENGE -d code_challenge_method=S256
```

3. The user enters the user name and the password. The browser sends the form to the address in the HTML page. The function `form_action` reads this address:

```bash
LOCATION=$(curl -sS -b $JAR -c $JAR -o /dev/null -w '%{redirect_url}' "$(form_action < login.html)" \
  --data-urlencode username=anna --data-urlencode password=Lab-Passw0rd-anna)
echo "$LOCATION"
```

The answer is a redirect to `http://localhost:5173/callback?state=…&iss=…&code=…`. The password goes only to Keycloak. The application does not see it.

4. The application compares `state` with its own value. If the values are different, it stops:

```bash
[ "$(query_param state "$LOCATION")" = "$STATE" ] && echo "state is correct"
CODE=$(query_param code "$LOCATION")
```

5. The application exchanges the code for tokens. You have 60 seconds, and you can use the code only one time:

```bash
curl -sS $OIDC/token -d grant_type=authorization_code -d client_id=shipment-spa \
  -d code=$CODE -d code_verifier=$VERIFIER --data-urlencode redirect_uri=$CB > tokens.json
AT=$(jq -r .access_token tokens.json); RT=$(jq -r .refresh_token tokens.json); IDT=$(jq -r .id_token tokens.json)
jq '{token_type, expires_in, refresh_expires_in, scope}' tokens.json
```

6. Read the claims of the access token:

```bash
jwt $AT | jq '.[1] | {iss, aud, azp, typ, acr, scope, resource_access, exp}'
```

```json
{
  "iss": "https://localhost:18443/realms/logistics",
  "aud": "shipment-api",
  "azp": "shipment-spa",
  "typ": "Bearer",
  "acr": "pwd",
  "scope": "openid email profile shipments",
  "resource_access": {
    "shipment-api": { "roles": ["shipment-viewer", "shipment-dispatcher"] }
  },
  "exp": 1798221238
}
```

Anna also has the role `invoice-reader`. It is not in this token, because the client does not have the scope `invoices`. If an attacker gets the token, the billing API stays safe.

7. Call the API:

```bash
curl -sS http://localhost:19001/shipments -H "Authorization: Bearer $AT"
```

8. Get new tokens before the access token expires. The application does this without the user:

```bash
curl -sS $OIDC/token -d grant_type=refresh_token -d client_id=shipment-spa -d refresh_token=$RT > tokens2.json
jq '{expires_in, refresh_expires_in}' tokens2.json
```

9. Simulate an attacker who uses the first refresh token again:

```bash
curl -sS $OIDC/token -d grant_type=refresh_token -d client_id=shipment-spa -d refresh_token=$RT; echo
curl -sS $OIDC/token -d grant_type=refresh_token -d client_id=shipment-spa \
  -d refresh_token=$(jq -r .refresh_token tokens2.json); echo
```

The two requests give an error. Keycloak found the second use of a token, and it stopped the session of this client. The realm settings `revokeRefreshToken: true` and `refreshTokenMaxReuse: 0` cause this protection. The attacker has no valid refresh token. The SSO session continues, thus the user gets new tokens without a password.

### A short form for the subsequent scenarios

The functions `login` and `redeem` in `lab.sh` do steps 1 through 5. They set `$AT`, `$RT` and `$IDT`. The command `unset JAR` deletes the cookies, as a new private browser window does.

```bash
unset JAR
login shipment-spa http://localhost:5173/callback anna Lab-Passw0rd-anna openid
redeem shipment-spa http://localhost:5173/callback
```

### Connect the application

**SPA:** Use a maintained library. Do not write your own token code. This example uses `keycloak-js`:

```js
import Keycloak from 'keycloak-js';

const keycloak = new Keycloak({
  url: 'https://localhost:18443', realm: 'logistics', clientId: 'shipment-spa',
});

await keycloak.init({
  onLoad: 'login-required',
  pkceMethod: 'S256',
  redirectUri: 'http://localhost:5173/callback',
});

export async function api(path, options = {}) {
  await keycloak.updateToken(30);          // new token if less than 30 seconds are left
  return fetch('http://localhost:19001' + path, {
    ...options,
    headers: { ...options.headers, Authorization: 'Bearer ' + keycloak.token },
  });
}
```

The API must also permit the origin of the SPA (CORS). In the lab, the variable CORS\_ORIGIN of the shipment API has the value `http://localhost:5173`.

**Mobile application:** Use AppAuth for iOS or Android. Make a different client for each platform, with these rules:

| Item | Rule |
| --- | --- |
| Login page | Use the system browser (`ASWebAuthenticationSession` or Custom Tabs). Do not use an embedded web view, because it can read the password. |
| Redirect URI | Use an HTTPS link that your application owns (Universal Link or App Link). A different application can also register a custom scheme, for example `acme://`. |
| Refresh token | Keep it in the iOS Keychain or in Android Keystore storage. |
| Long offline use | Use the scope `offline_access` only if users must stay logged in for weeks. |

### Pitfalls

- **Tokens in `localStorage`.** One XSS error gives the tokens to an attacker. Keep the tokens in memory. For important data, use the BFF of Scenario 2.
- **Redirect URI with a wildcard.** The value `https://app.example.com/*` lets an attacker use an open redirect in your application. Write the full address.
- **`webOrigins: "*"`.** All web sites can then read the answer of the token endpoint. Write each origin.
- **Two browser tabs that refresh at the same time.** With `refreshTokenMaxReuse: 0`, the second tab stops the session. Use one tab to refresh the tokens (Web Locks API), or use a BFF that locks its session during the refresh (Scenario 2).
- **Silent login in an iframe.** Browsers block third-party cookies. If the application and Keycloak are on different sites, `silentCheckSsoRedirectUri` does not operate reliably.

## Scenario 2: web application with a backend (BFF)

**Use case:** The back office has a web application. It shows customer data, thus no token must get into the browser. The backend keeps the tokens. The browser gets only a cookie that JavaScript cannot read.

This pattern has the name backend-for-frontend (BFF). It is the best selection for new web applications.

### Configuration

The client `backoffice-web` is confidential. It authenticates with a secret and it also uses PKCE:

```json
{
  "clientId": "backoffice-web",
  "publicClient": false,
  "clientAuthenticatorType": "client-secret",
  "secret": "lab-only-backoffice-secret",
  "redirectUris": ["http://localhost:4180/oauth2/callback"],
  "attributes": { "pkce.code.challenge.method": "S256" },
  "defaultClientScopes": ["basic", "acr", "roles", "profile", "email", "shipments"],
  "optionalClientScopes": ["invoices"],
  "protocolMappers": [{
    "name": "nonce-in-refreshed-id-token", "protocol": "openid-connect",
    "protocolMapper": "oidc-nonce-backwards-compatible-mapper", "config": {}
  }]
}
```

### Do it with curl

The backend can send the login parameters directly to Keycloak before the browser starts. This is a pushed authorization request (PAR). The user cannot read or change the parameters in the URL.

1. The backend sends the parameters and its secret:

```bash
CB=http://localhost:4180/oauth2/callback
BFF=backoffice-web:lab-only-backoffice-secret
pkce
curl -sS $OIDC/ext/par/request -u $BFF -d response_type=code -d scope=openid \
  -d state=s1 -d nonce=n1 -d code_challenge=$CHALLENGE -d code_challenge_method=S256 \
  --data-urlencode redirect_uri=$CB | tee par.json; echo
```

2. The browser gets only the client ID and a reference. The reference is valid for 60 seconds. The function `browse` keeps the cookies and obeys the redirects. The function `submit` sends the form:

```bash
unset JAR
browse $OIDC/auth -G -d client_id=backoffice-web --data-urlencode request_uri=$(jq -r .request_uri par.json)
submit username=anna password=Lab-Passw0rd-anna
got_code
```

3. The backend exchanges the code. The secret goes from server to server:

```bash
redeem backoffice-web $CB -u $BFF
jwt $AT | jq -c '.[1] | {aud, azp, scope}'
```

4. Send the request without the secret. The answer is `unauthorized_client`:

```bash
curl -sS $OIDC/token -d grant_type=authorization_code -d client_id=backoffice-web -d code=x; echo
```

To make PAR mandatory, set the client attribute `require.pushed.authorization.requests` to `true`. Before you do this, make sure that your library can use PAR.

### Connect the application

The lab uses `oauth2-proxy` as the BFF. You do not have to change the application code. The proxy does the login and keeps the tokens in Redis. It adds the access token to each API request.

These lines in `bff/alpha.yaml` are the important ones:

```yaml
providers:
  - id: keycloak
    provider: oidc
    clientID: backoffice-web
    code_challenge_method: S256
    loginURL: https://localhost:18443/realms/logistics/protocol/openid-connect/auth    # browser
    redeemURL: http://keycloak:8080/realms/logistics/protocol/openid-connect/token     # container
    backendLogoutURL: http://keycloak:8080/realms/logistics/protocol/openid-connect/logout?id_token_hint={id_token}
    oidcConfig:
      issuerURL: https://localhost:18443/realms/logistics                              # same as "iss"
      skipDiscovery: true
      jwksURL: http://keycloak:8080/realms/logistics/protocol/openid-connect/certs     # container
injectRequestHeaders:
  - name: Authorization
    values:
      - claim: access_token
        prefix: "Bearer "
```

Examine the behavior from the position of the browser:

```bash
curl -sS -o /dev/null -w 'API without a session: HTTP %{http_code}\n' http://localhost:4180/api/shipments
unset JAR
browse http://localhost:4180/
submit username=anna password=Lab-Passw0rd-anna
browse "$LOCATION"
browse http://localhost:4180/api/shipments; echo "$PAGE"
grep oauth2_proxy $JAR | cut -c1-90
```

The browser has only the cookie `_oauth2_proxy`. It does not have a token. An API request without a session gets HTTP 401, not a redirect to an HTML page.

To connect your own web application, change the upstream `backoffice` in `bff/alpha.yaml` to its URL.

If your backend does the login itself, use the OIDC module of your framework. This example is for Spring Security. It sets the public issuer and the internal URLs, and it does not read the discovery document:

```java
@Bean
ClientRegistrationRepository clients(@Value("${BACKOFFICE_SECRET}") String secret) {
  String issuer = "https://localhost:18443/realms/logistics";                                // public URL
  String internal = "http://keycloak:8080/realms/logistics/protocol/openid-connect";         // container
  return new InMemoryClientRegistrationRepository(ClientRegistration.withRegistrationId("keycloak")
      .clientId("backoffice-web").clientSecret(secret)
      .authorizationGrantType(AuthorizationGrantType.AUTHORIZATION_CODE)
      .redirectUri("{baseUrl}/login/oauth2/code/{registrationId}")
      .scope("openid", "profile", "email")
      .issuerUri(issuer)                                                                     // compares "iss"
      .authorizationUri(issuer + "/protocol/openid-connect/auth")
      .tokenUri(internal + "/token").jwkSetUri(internal + "/certs")
      .userNameAttributeName("sub").build());
}
```

**NOTE:** Spring Boot uses a different redirect URI. Add `http://localhost:8080/login/oauth2/code/keycloak`, or your address, to the client. The client must also send PKCE. Spring Security 7 does this by default ([documentation](https://docs.spring.io/spring-security/reference/7.0/reactive/oauth2/client/core.html)). For Spring Security 6, set PKCE to on in the authorization request resolver.

### Pitfalls

- **Session cookie without protection.** Set `Secure`, `HttpOnly` and `SameSite=Lax` or `Strict`. The lab uses HTTP, thus it sets `--cookie-secure=false`. Do not copy this value to production.
- **CSRF.** The browser sends the cookie automatically. `SameSite=Lax` blocks a POST request from a different site, but not from a subdomain of your site. If you have such subdomains, add a CSRF token or a mandatory custom header.
- **The proxy sends the token to all upstreams.** `injectRequestHeaders` applies to each upstream. Do not put an application that you do not control behind the same proxy.
- **Tokens in the cookie, without a session store.** This is the default of oauth2-proxy. Parallel requests then use the same refresh token two times, and Keycloak stops the session. Large tokens also cause HTTP 431. Use Redis: the proxy locks the session during a refresh.
- **Structured configuration (`--alpha-config`).** The oauth2-proxy project can change this format. Use a fixed version, and read the release notes before you update.

* **The session stops at the first refresh.** The log of the proxy shows `id_token nonce claim does not match the session nonce`. Keycloak does not put the `nonce` into a refreshed ID token, but the proxy compares it. The mapper `oidc-nonce-backwards-compatible-mapper` corrects this. Do not disable the nonce check.

## Scenario 3: protect an API

**Use case:** The shipment API gets requests from the SPA, from the BFF and from a command-line tool. It must accept only the tokens that Keycloak made for this API. Dispatchers can change shipments. Viewers can only read them.

### Configuration

Three objects in the realm operate together:

| Object | Function |
| --- | --- |
| Client `shipment-api` with the roles `shipment-viewer` and `shipment-dispatcher` | It represents the API. All login flows are off. |
| Client scope `shipments` with an audience mapper | It adds `shipment-api` to the claim `aud`. |
| Scope mapping from `shipments` to the two roles | It lets these roles into the token. |

Add the client scope `shipments` to a client, and this client can call the API. Remove the scope, and the client cannot call the API. You do not have to change the API.

```json
{
  "name": "shipments",
  "protocol": "openid-connect",
  "attributes": { "include.in.token.scope": "true" },
  "protocolMappers": [{
    "name": "aud-shipment-api",
    "protocol": "openid-connect",
    "protocolMapper": "oidc-audience-mapper",
    "config": { "included.client.audience": "shipment-api", "access.token.claim": "true", "id.token.claim": "false" }
  }]
}
```

### Do it with curl

1. Get a token for Viktor, who is a viewer:

```bash
CB=http://localhost:5173/callback; API=http://localhost:19001
unset JAR
login shipment-spa $CB viktor Lab-Passw0rd-viktor openid
redeem shipment-spa $CB
```

2. Send five requests, and compare the results with the table:

```bash
show() { curl -sS -o /dev/null -D - "$@" | grep -iE '^HTTP|^www-auth'; }
show $API/shipments                                                     # A
show $API/shipments -H "Authorization: Bearer $AT"                      # B
show -X POST $API/shipments/S-1001/dispatch -H "Authorization: Bearer $AT"   # C
show $API/shipments -H "Authorization: Bearer $IDT"                     # D
show http://localhost:19002/invoices/S-1001 -H "Authorization: Bearer $AT"   # E
```

| Request | Result | Reason |
| --- | --- | --- |
| A: no token | 401 `invalid_request` | The API does not know the caller. |
| B: read the shipments | 200 | The audience and the role are correct. |
| C: dispatch a shipment | 403 `insufficient_scope` | The token is valid, but the role is missing. A new login does not help. |
| D: ID token | 401 `invalid_token` | The ID token has the audience `shipment-spa`. |
| E: billing API | 401 `invalid_token` | The token is not for `billing-api`. |

3. Keycloak can also examine a token (introspection). The API must authenticate:

```bash
curl -sS $OIDC/token/introspect -u shipment-api:lab-only-shipment-api-secret -d token=$AT | jq '{active, username, aud, client_id}'
```

| Method | Advantage | Disadvantage |
| --- | --- | --- |
| Local validation with the public keys | Fast. The API operates if Keycloak is not available for a short time. | A revoked token stays valid until `exp`. |
| Introspection | The API sees a logout or a disabled user immediately. | One more request for each call. Keycloak must be available. |

Use local validation as the usual method. Use introspection for operations that can cause large damage, for example payments.

### Connect the application

An API must do all of these checks. This code is from `api/app.py`:

```python
jwks = jwt.PyJWKClient(f"{BACKEND}/protocol/openid-connect/certs", cache_keys=True, lifespan=300)

key = jwks.get_signing_key_from_jwt(token)
claims = jwt.decode(
    token, key.key,
    algorithms=["RS256"],        # never read the list of permitted algorithms from the token
    audience="shipment-api",     # rejects a token for a different API
    issuer="https://localhost:18443/realms/logistics",   # the public URL
    leeway=10,                   # permits a small clock difference
    options={"require": ["exp", "iat", "iss", "aud", "sub"]})
roles = claims.get("resource_access", {}).get("shipment-api", {}).get("roles", [])
```

Spring Boot must have these properties. Without `audiences`, Spring does not examine the claim `aud`:

```yaml
spring:
  security:
    oauth2:
      resourceserver:
        jwt:
          issuer-uri: https://localhost:18443/realms/logistics
          jwk-set-uri: http://keycloak:8080/realms/logistics/protocol/openid-connect/certs
          audiences: shipment-api
```

**NOTE:** Spring reads authorities from the claim `scope`. To use the claim `resource_access`, write a `JwtAuthenticationConverter`.

### Pitfalls

- **No audience validation.** This is the most frequent error in APIs. Each token of the realm can then open the API, also a token for a different application.
- **Roles without a client.** A realm role with the name `admin` has a different meaning in each application. Use client roles for permissions.
- **`fullScopeAllowed: true`.** This is the default value for new clients. The token then contains all roles of the user. Keycloak 26.8 marks this switch as deprecated. Set it to `false`.
- **The API gets the keys for each request.** Keep the keys in a cache. When the API finds an unknown `kid`, it must get the keys one more time.
- **401 and 403 are not the same.** Send 401 when the token is missing or invalid. Send 403 when the token is valid but the role is missing. If you send 401 for a missing role, some clients start an endless login loop.
- **`sub` and `preferred_username`.** Use `sub` as the key in your database. A user name can change.

## Scenario 4: service without a user

**Use case:** Each night, the job `invoice-worker` reads invoices from the billing API. There is no user and no browser. A shared secret in a configuration file is a risk, because it can get into Git or into logs. Thus, the job authenticates with a private key. Keycloak has only the public key.

### Configuration

```json
{
  "clientId": "invoice-worker",
  "clientAuthenticatorType": "client-jwt",
  "serviceAccountsEnabled": true,
  "standardFlowEnabled": false,
  "fullScopeAllowed": false,
  "attributes": { "token.endpoint.auth.signing.alg": "RS256", "use.jwks.string": "true" },
  "defaultClientScopes": ["basic", "roles", "invoices"]
}
```

The job has a technical user, `service-account-invoice-worker`. This user has only the role `invoice-reader`.

### Do it with curl

1. Make the key pair. The private key stays with the job:

```bash
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out keys/invoice-worker.key 2>/dev/null
chmod 600 keys/invoice-worker.key
```

2. Make the public key set (JWKS) and give it to Keycloak:

```bash
JWK=$(public_jwk keys/invoice-worker.key); KID=$(thumbprint "$JWK")
JWKS=$(jq -c --arg kid "$KID" '{keys: [. + {kid: $kid, use: "sig", alg: "RS256"}]}' <<<"$JWK")
kcadm config credentials --server http://localhost:8080 --realm master --user admin --password pass
CID=$(kcadm get clients -r logistics -q clientId=invoice-worker --fields id --format csv --noquotes)
jq -n --arg jwks "$JWKS" '{attributes: {"use.jwks.string": "true", "jwks.string": $jwks}}' |
  kcadm update clients/$CID -r logistics --merge -f -
```

3. The job makes a short JWT and signs it. The JWT is the proof of its identity:

```bash
assertion() {
  local now=$(date +%s)
  sign_jwt keys/invoice-worker.key "{\"alg\":\"RS256\",\"typ\":\"JWT\",\"kid\":\"$KID\"}" \
    "{\"iss\":\"invoice-worker\",\"sub\":\"invoice-worker\",\"aud\":\"$1\",
      \"jti\":\"$(openssl rand -hex 16)\",\"iat\":$now,\"exp\":$((now + 30))}"
}
ASSERTION=$(assertion $KC/realms/logistics)
jwt $ASSERTION
```

4. The job gets an access token and calls the billing API:

```bash
get_service_token() {
  curl -sS $OIDC/token -d grant_type=client_credentials \
    -d client_assertion_type=urn:ietf:params:oauth:client-assertion-type:jwt-bearer -d client_assertion=$1
}
SERVICE_TOKEN=$(get_service_token $ASSERTION | jq -r .access_token)
curl -sS http://localhost:19002/invoices/S-1001 -H "Authorization: Bearer $SERVICE_TOKEN"
```

5. Send the same assertion again. Then send an assertion with the internal URL as the audience:

```bash
get_service_token $ASSERTION; echo
get_service_token $(assertion http://keycloak:8080/realms/logistics); echo
```

The first answer is `Token reuse detected`. The second answer is `Invalid token audience`. The claim `aud` must always contain the public issuer, also when the job uses the internal URL.

### Connect the application

| Platform | Recommended method |
| --- | --- |
| Kubernetes | Federated client authentication. The job uses its Kubernetes service account token. You do not have to keep a key or a secret. |
| Virtual machine or CI system | Signed JWT with a private key, as in this scenario |
| Old software that can use only a secret | Client secret from a secret manager, with client secret rotation (supported in Keycloak 26.8) |

The job must keep the access token until approximately 30 seconds before `expires_in`. Then it gets a new token. There is no refresh token in this flow.

### Pitfalls

- **A new token for each request.** This makes a large load on Keycloak. Keep the token in memory.
- **One client for many services.** The logs do not show which service did an operation. Make one client for each service.
- **Key change without an overlap.** Put the old key and the new key in the JWKS. Change the job. Then remove the old key. If the job can publish a JWKS URL, use the setting “Use JWKS URL”, because Keycloak then gets new keys automatically.
- **Admin roles for a service account.** Do not give `realm-admin` to a job. Give it the smallest role. Refer to “Administration as code”.

## Scenario 5: call a downstream API for the user

**Use case:** Anna opens a shipment and selects its invoice. The shipment API must call the billing API for Anna. The token of Anna is only for `shipment-api`, thus the billing API rejects it. The correct solution is token exchange. The incorrect solution is a token that is valid for all APIs.

### Configuration

The client `shipment-api` has two additional settings:

```json
{
  "clientId": "shipment-api",
  "publicClient": false,
  "attributes": { "standard.token.exchange.enabled": "true" },
  "optionalClientScopes": ["invoices"]
}
```

Keycloak does an exchange only if all of these conditions are correct:

- The client that sends the request is confidential, and its setting “Standard token exchange” is on.
- This client is in the claim `aud` of the token that it sends, or Keycloak made the token for this client.
- The user has a role for the new audience.

### Do it with curl

1. Get the token of Anna. She sends it to the shipment API:

```bash
CB=http://localhost:5173/callback
unset JAR
login shipment-spa $CB anna Lab-Passw0rd-anna openid
redeem shipment-spa $CB
```

2. The shipment API exchanges the token:

```bash
exchange() {
  curl -sS $OIDC/token -u shipment-api:lab-only-shipment-api-secret \
    -d grant_type=urn:ietf:params:oauth:grant-type:token-exchange \
    -d subject_token_type=urn:ietf:params:oauth:token-type:access_token -d subject_token=$1 "${@:2}"
}
exchange $AT -d scope=invoices -d audience=billing-api > exchanged.json
BILLING_TOKEN=$(jq -r .access_token exchanged.json)
```

3. Compare the two tokens:

```bash
for t in $AT $BILLING_TOKEN; do jwt $t | jq -c '.[1] | {sub, azp, aud, scope, exp}'; done
```

The claim `sub` is the same: the user is Anna. The claims `azp` and `aud` are different: `shipment-api` calls `billing-api`. The new token expires at the same time as the first token, or before it.

4. Call the billing API with the new token. Then let the sample API do the full sequence:

```bash
curl -sS http://localhost:19002/invoices/S-1001 -H "Authorization: Bearer $BILLING_TOKEN"
curl -sS http://localhost:19001/shipments/S-1001/invoice -H "Authorization: Bearer $AT"
```

5. Cause two usual errors. The table shows these errors and a third one:

```bash
exchange $AT -d audience=billing-api; echo                              # scope is missing
curl -sS $OIDC/token -u backoffice-web:lab-only-backoffice-secret \
  -d grant_type=urn:ietf:params:oauth:grant-type:token-exchange -d subject_token=$AT \
  -d subject_token_type=urn:ietf:params:oauth:token-type:access_token; echo   # setting is off
```

| Error text | Cause |
| --- | --- |
| `Requested audience not available: billing-api` | The scope is not in the request, or the user has no role for this audience. |
| `Client is not within the token audience` | The API sent a token that is for a different API. |
| `Standard token exchange is not enabled for the requested client` | The setting of the client is off. |

### Connect the application

The function `shipment_invoice` in `api/app.py` shows the exchange in Python. In your code, keep the new token in a cache until it expires. Use the hash of the first token and the audience as the key. Thus you do not send an exchange request for each call.

### Pitfalls

- **Old instructions on the web.** Many pages show the legacy exchange (`token-exchange:v1`) with fine-grained permissions. It is a deprecated preview feature. Use the standard exchange. It is on by default.
- **The audience parameter does not add an audience.** It only removes the other audiences. The client scope adds the audience.
- **Too many scopes.** By default, the API can request scopes that the first token did not have. If this is a risk, use a client policy with the executor `downscope-assertion-grant-enforcer`.
- **Tokens with DPoP.** Keycloak rejects the exchange of a DPoP token that was made for a different client. Refer to Scenario 9 before you use the two functions together.

## Scenario 6: command-line tool or device

**Use case:** Operators use the tool `ops-cli` on a server through SSH. The server has no browser. The operator approves the login on a laptop or on a telephone.

### Configuration

```json
{
  "clientId": "ops-cli",
  "publicClient": true,
  "standardFlowEnabled": false,
  "attributes": {
    "oauth2.device.authorization.grant.enabled": "true",
    "pkce.code.challenge.method": "S256"
  }
}
```

### Do it with curl

1. The tool gets a device code and a user code:

```bash
pkce
curl -sS $OIDC/auth/device -d client_id=ops-cli --data-urlencode "scope=openid" \
  -d code_challenge=$CHALLENGE -d code_challenge_method=S256 | tee device.json | jq .
```

The tool shows `verification_uri` and `user_code` to the operator. It keeps `device_code` secret.

2. The tool sends a request each 5 seconds. Before the approval, the answer is `authorization_pending`:

```bash
poll() {
  curl -sS $OIDC/token -d grant_type=urn:ietf:params:oauth:grant-type:device_code -d client_id=ops-cli \
    -d device_code=$(jq -r .device_code device.json) -d code_verifier=$VERIFIER
}
poll; echo
```

If the tool does not obey the value `interval`, Keycloak sends `slow_down`.

3. The operator opens the address, logs in and approves the request. You can do this step in a real browser, or with these commands:

```bash
unset JAR
browse "$(jq -r .verification_uri_complete device.json)"
submit username=anna password=Lab-Passw0rd-anna
submit accept=Yes
grep -oE 'Device Login Successful' <<<"$PAGE"
```

4. The subsequent request of the tool gets the tokens:

```bash
sleep 6
poll > device-tokens.json
jwt $(jq -r .access_token device-tokens.json) | jq -c '.[1] | {preferred_username, azp, aud}'
```

### Connect the application

The command-line tools of large cloud suppliers operate in the same way. In your tool, show the user code clearly. Keep the refresh token in the credential store of the operating system, not in a text file.

If the tool operates on a computer that has a browser, use Scenario 1. Start a small HTTP server on `http://127.0.0.1:<port>` for the redirect.

### Pitfalls

- **Phishing.** An attacker starts the flow and sends the code to a user. If the user approves it, the attacker gets the tokens. Tell the users to approve only a login that they started. Set the flow to on only for the clients that must have it.
- **Long life of the user code.** The default value is 600 seconds. Decrease it to 300 seconds in the realm settings.
- **No PKCE.** Some clients do not send `code_challenge`. Set the client attribute for PKCE, and make sure that a request without PKCE gives an error.

## Scenario 7: MFA for important operations (step-up)

**Use case:** Omar reads invoices with a password login. When he approves an invoice, he must also enter a one-time password (OTP). Users do not get an OTP question at each login, but the money is protected.

### Configuration

The realm connects names to levels of authentication (LoA): `pwd` is level 1 and `mfa` is level 2. The realm attribute `acr.loa.map` contains this map. The flow `browser-step-up` has one conditional sub-flow for each level:

| Sub-flow | Conditions | Step | Max age |
| --- | --- | --- | --- |
| `step-up-level-1` | Level of authentication = 1 | Username Password Form | 36000 s |
| `step-up-level-2` | Level of authentication = 2, and the user has an OTP device | OTP Form | 300 s |

Max age is the time during which Keycloak accepts the level again without a new question. If each approval must have a new OTP, set max age to 0.

### Do it with curl

1. Omar logs in with a password. The BFF also requests the scope `invoices`:

```bash
CB=http://localhost:4180/oauth2/callback; BFF=backoffice-web:lab-only-backoffice-secret
unset JAR
login backoffice-web $CB omar Lab-Passw0rd-omar "openid invoices"
redeem backoffice-web $CB -u $BFF
jwt $AT | jq -c '.[1] | {preferred_username, acr}'
```

2. He sends a request to approve an invoice. The billing API rejects the request, and it tells the client which level is necessary (RFC 9470):

```bash
curl -sS -o /dev/null -D - -X POST http://localhost:19002/invoices/S-1001/approve -H "Authorization: Bearer $AT" | grep -iE '^HTTP|^www-auth'
```

```text
HTTP/1.1 401 UNAUTHORIZED
WWW-Authenticate: Bearer error="insufficient_user_authentication", error_description="a higher authentication level is necessary", acr_values="mfa"
```

3. The client starts a new login with `acr_values=mfa`. The SSO session is active, thus Keycloak does not ask for the password. It asks only for the OTP. The function `totp` calculates the code from the lab secret of Omar:

```bash
login backoffice-web $CB omar Lab-Passw0rd-omar "openid invoices" -d acr_values=mfa
submit otp=$(totp LabTotpSecret0000001)
got_code
redeem backoffice-web $CB -u $BFF
jwt $AT | jq -c '.[1] | {preferred_username, acr}'
```

The first command shows `No code. Keycloak shows a page.` with the field `otp`. This is correct, because the OTP is not sent yet.

**NOTE:** You can use each OTP only one time. If you get `Invalid authenticator code`, wait 30 seconds. Then do step 3 again.

4. Approve the invoice:

```bash
curl -sS -X POST http://localhost:19002/invoices/S-1001/approve -H "Authorization: Bearer $AT"
```

### Connect the application

- The API compares the claim `acr` with the level that the operation must have. The function `approve` in `api/app.py` shows this check.
- When the client gets `insufficient_user_authentication`, it starts a new login with the given `acr_values`.
- After the login, the client examines `acr` again. The user can remove `acr_values` from the URL, because it is only a request. To make the level mandatory, use the parameter `claims` with `"essential": true`, or use PAR.

**Passkeys:** A passkey is safer than a password with an OTP, because phishing does not operate against it. Passkeys are supported in Keycloak 26.8. To use them, go to **Authentication > Policies > WebAuthn Passwordless Policy** and set **Enable Passkeys** to on. You cannot do a passkey login with curl. In the flow of this lab, a passkey login gives level 1 only. If a passkey must give the level `mfa`, change the flow.

### Pitfalls

**WARNING:** Do not let a user register the first OTP device with only a password. If you do, an attacker with a stolen password can register a device and get `acr: mfa`. There are two locations where this can occur:

- **The step-up flow.** Without the condition **Condition - user configured**, the OTP Form lets a user without a device register one. With this condition, Keycloak skips level 2 and the token has `acr: pwd`. The lab uses the condition.
- **The Account Console.** A user without a device can register one there after a password login. Thus, when you add an account, make **Configure OTP** a required action. Then the correct user registers the device at the first login. Also monitor the event `UPDATE_CREDENTIAL`.

* **The API does not examine `acr`.** Keycloak only writes the level into the token. The API makes the decision.
* **The levels are in the incorrect sequence.** Put level 1 before level 2 in the flow. If you do not, all users get the OTP question at the first login.
* **No recovery method.** Users lose telephones. Prepare recovery codes or a help desk procedure that identifies the user.
* **Password grant and service accounts.** These flows do not use the browser flow. A token from them has the default level, thus an API that must have `mfa` rejects it.

## Scenario 8: login through an external identity provider

**Use case:** A partner carrier has its own identity provider (IdP). The employees of the partner must use your application with their own accounts. Your company does not manage their passwords. Keycloak operates as a broker: your applications accept tokens only from Keycloak.

The realm `partner` simulates the external IdP. The same steps apply to Microsoft Entra ID, Okta or Google.

### Configuration

```json
{
  "alias": "partner",
  "providerId": "oidc",
  "trustEmail": false,
  "firstBrokerLoginFlowAlias": "first broker login",
  "config": {
    "issuer": "https://localhost:18443/realms/partner",
    "authorizationUrl": "https://localhost:18443/realms/partner/protocol/openid-connect/auth",
    "tokenUrl": "http://localhost:8080/realms/partner/protocol/openid-connect/token",
    "jwksUrl": "http://localhost:8080/realms/partner/protocol/openid-connect/certs",
    "useJwksUrl": "true", "validateSignature": "true",
    "clientId": "acme-logistics", "clientSecret": "…",
    "pkceEnabled": "true", "pkceMethod": "S256", "syncMode": "FORCE"
  }
}
```

The browser uses `authorizationUrl`. The Keycloak container uses `tokenUrl` and `jwksUrl`. In this lab the container calls itself, thus `localhost:8080` is correct here.

A mapper changes the external group `carrier-agents` into the role `shipment-viewer`. With `syncMode: FORCE`, Keycloak does this at each login. If the partner removes the user from the group, the user loses the role at the next login.

### Do it with curl

1. Start the login with `kc_idp_hint=partner`. Keycloak sends the browser directly to the partner:

```bash
CB=http://localhost:5173/callback
unset JAR; pkce
browse $OIDC/auth -G -d response_type=code -d client_id=shipment-spa -d scope=openid -d state=s1 -d nonce=n1 \
  -d code_challenge=$CHALLENGE -d code_challenge_method=S256 --data-urlencode redirect_uri=$CB \
  -d kc_idp_hint=partner
form_action <<<"$PAGE" | cut -d'?' -f1
```

The form is in the realm `partner`. Acme Logistics does not see the password of Pia.

2. Log in as Pia. The browser goes back to the realm `logistics`, and then to the application:

```bash
submit username=pia password=Lab-Passw0rd-pia
got_code
redeem shipment-spa $CB
jwt $AT | jq '.[1] | {iss, preferred_username, email_verified, resource_access}'
```

The issuer is your realm, not the partner. Your APIs do not change when you add an IdP.

### Connect a real identity provider

1. In your realm, open **Identity providers**.
2. Select **OpenID Connect v1.0**.
3. Copy the redirect URI from this page.
4. At the external IdP, register this URI for a web application.
5. In Keycloak, enter the discovery endpoint of the IdP. Keycloak then reads all URLs.
6. Enter the client ID and the client secret.
7. Set PKCE to on, with the method S256.
8. Add a mapper for each role. Set the sync mode to **Force**.
9. Do a test with a new user. Then do a test with a user whose email address is in your realm.

### Pitfalls

**WARNING:** If the IdP does not make sure that the user owns the email address, set **Trust Email** to off. With **Trust Email** and automatic account linking, an attacker can use the email address of a different user. The attacker then gets the local account.

- **Automatic account link.** The default flow “first broker login” asks the user to prove that the local account is correct. Do not remove this step to make the login shorter.
- **Admin roles from an IdP.** From version 26.8.0, mappers cannot give admin roles by default. An administrator with `manage-realm` must set **Allow granting admin roles via mappers** to on. If admin roles from the IdP are not necessary, keep this switch off.
- **Local logout only.** A logout in your realm does not always stop the session at the partner. Set the logout URL of the IdP, and do a test.
- **`syncMode: IMPORT`.** Keycloak then reads the roles only at the first login. A user keeps old permissions after the partner removes them.
- **Offboarding.** When the partner disables a user, the session in your realm continues until its maximum time. Use a short SSO session for partner users, or let the partner manage users through SCIM.

* **Email address that is not verified.** Pia has `email_verified: false`. The BFF of Scenario 2 thus rejects her login with HTTP 500. To correct this, let Keycloak send a verification email. As an alternative, set Trust Email to on, but obey the warning at the start of this list.

## Scenario 9: tokens that a thief cannot use (DPoP)

**Use case:** The mobile application operates on devices that you do not control. If an attacker copies an access token, the token must have no value. DPoP (RFC 9449) connects the token to a private key of the client. The client signs each request.

### Configuration

DPoP is on by default in Keycloak 26.8. A client can use it without a change in the realm. To make it mandatory for a client, set the switch **Require DPoP bound tokens** in the client settings. Its client attribute is `dpop.bound.access.tokens`.

### Do it with curl

1. The client makes a key pair. On a telephone, the key is in the secure hardware:

```bash
CB=http://localhost:5173/callback; API=http://localhost:19001
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out keys/dpop.key 2>/dev/null
```

2. Log in. The parameter `dpop_jkt` connects the code to the key. The token request contains a DPoP proof:

```bash
unset JAR
login shipment-spa $CB anna Lab-Passw0rd-anna openid -d dpop_jkt=$(thumbprint "$(public_jwk keys/dpop.key)")
redeem shipment-spa $CB -H "DPoP: $(dpop keys/dpop.key POST $OIDC/token)"
jq -r .token_type <<<"$TOKENS"
jwt $AT | jq -c '.[1].cnf'
```

The token type is `DPoP`. The claim `cnf.jkt` contains the hash of the public key.

3. Examine a proof. It is valid only for one method, one URL, one token and a short time:

```bash
PROOF=$(dpop keys/dpop.key GET $API/shipments "$AT")
jwt $PROOF
```

4. Call the API as the client. Then call it as a thief who has the token and an old proof:

```bash
PROOF=$(dpop keys/dpop.key GET $API/shipments "$AT")                       # a proof is valid for 60 seconds
curl -sS $API/shipments -H "Authorization: DPoP $AT" -H "DPoP: $PROOF"    # client: 200
curl -sS $API/shipments -H "Authorization: Bearer $AT"                     # thief: no proof
curl -sS $API/shipments -H "Authorization: DPoP $AT" -H "DPoP: $PROOF"    # thief: old proof
```

5. Refresh the tokens. For a public client, the refresh token is also connected to the key:

```bash
curl -sS $OIDC/token -d grant_type=refresh_token -d client_id=shipment-spa -d refresh_token=$RT; echo
curl -sS $OIDC/token -d grant_type=refresh_token -d client_id=shipment-spa -d refresh_token=$RT \
  -H "DPoP: $(dpop keys/dpop.key POST $OIDC/token)" | jq '{token_type, expires_in}'
```

The first request has no proof, and Keycloak rejects it. The second request is successful.

### Connect the application

The client library and the API must support DPoP. Many API gateways and frameworks do not support it, or support only a part of it. Make sure of this before you start. The function `check_dpop` in `api/app.py` shows all the checks.

### Pitfalls

- **The API does not examine the claim `cnf`.** A DPoP token then operates as a usual bearer token, and you have no protection. This is the most dangerous error.
- **No list of used proofs.** The API must reject a second proof with the same `jti`. If you have more than one replica, put the list in a shared store, for example Redis.
- **A reverse proxy changes the URL.** The claim `htu` contains the public URL. The API must compare it with the public URL, not with the internal URL.
- **Clock difference.** The proof is valid for a short time. Use NTP on all servers.
- **Token exchange.** In Scenario 5, the API exchanges a token of a different client. Keycloak rejects this for a DPoP token. Only the client that owns the token can exchange it, with its own proof. A mobile application is a public client, thus it cannot do an exchange. If it must use a downstream API, send its requests through a BFF. The BFF then does the exchange.

## Sessions, logout and revocation

A logout has three different effects, and many applications do only one of them. The application session, the SSO session in Keycloak and the access token have different end times.

| Object | Where it is | It ends when |
| --- | --- | --- |
| Application session | Session store of the BFF (Redis) with a cookie in the browser, or memory of the SPA | The application deletes it |
| SSO session | Keycloak database, with a cookie in the browser | Logout, idle time or maximum time |
| Refresh token | Client | The SSO session ends, or you revoke the token |
| Access token | Client | `exp`. A local validation does not see a logout. |

### Recommended times

These values are a start point for a business application. Decrease them for applications with a high risk.

| Realm setting | Value | Effect |
| --- | --- | --- |
| Access token lifespan | 5 minutes | Maximum time that a stolen or old token operates |
| SSO session idle | 30 minutes | The user must log in again after this time without activity |
| SSO session max | 10 hours | One login for each work day |
| Revoke refresh token | On, with reuse 0 | Finds a stolen refresh token |

### Log out correctly

The application deletes its own session first. Then it sends the browser to the logout address with the ID token:

```bash
CB=http://localhost:5173/callback
unset JAR
login shipment-spa $CB anna Lab-Passw0rd-anna openid
redeem shipment-spa $CB
browse $OIDC/logout -G -d id_token_hint=$IDT --data-urlencode post_logout_redirect_uri=http://localhost:5173/
echo "$LOCATION"
```

Make sure that the SSO session is closed. The parameter `prompt=none` asks Keycloak not to show a page:

```bash
login shipment-spa $CB anna - openid -d prompt=none
```

The redirect contains `error=login_required`. If you do not send `id_token_hint`, Keycloak shows a page that asks the user to approve the logout.

**BFF:** The application sends the browser to `/oauth2/sign_out`. The proxy deletes its session. Then it closes the SSO session with `backendLogoutURL`:

```bash
unset JAR
browse http://localhost:4180/
submit username=anna password=Lab-Passw0rd-anna
browse "$LOCATION"
browse http://localhost:4180/oauth2/sign_out
browse http://localhost:4180/
grep -o 'name="password"' <<<"$PAGE"
```

The last page is the login form again. Without `backendLogoutURL`, the user is logged in again immediately, because the SSO session continues.

### Stop the access of a user immediately

**Use case:** An employee leaves the company at 10:00. The access must stop at 10:00, not at the end of the day. This example uses the service account `realm-automation`, which can only manage users.

1. Viktor is logged in:

```bash
unset JAR
login shipment-spa $CB viktor Lab-Passw0rd-viktor openid
redeem shipment-spa $CB
```

2. The automation gets an admin token, finds the user, disables the account and stops all sessions:

```bash
ADMIN=$KC/admin/realms/logistics
ADMIN_TOKEN=$(curl -sS $OIDC/token -u realm-automation:lab-only-automation-secret \
  -d grant_type=client_credentials -d scope=kc-admin-api | jq -r .access_token)
USER_ID=$(curl -sS "$ADMIN/users?username=viktor&exact=true" -H "Authorization: Bearer $ADMIN_TOKEN" | jq -r '.[0].id')
curl -sS -w 'disable: HTTP %{http_code}\n' -X PUT $ADMIN/users/$USER_ID -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H 'Content-Type: application/json' -d '{"enabled": false}'
curl -sS -w 'logout: HTTP %{http_code}\n' -X POST $ADMIN/users/$USER_ID/logout -H "Authorization: Bearer $ADMIN_TOKEN"
```

3. Examine what the old tokens can do:

```bash
curl -sS $OIDC/token -d grant_type=refresh_token -d client_id=shipment-spa -d refresh_token=$RT; echo
curl -sS $OIDC/token/introspect -u shipment-api:lab-only-shipment-api-secret -d token=$AT; echo
curl -sS http://localhost:19001/shipments -H "Authorization: Bearer $AT"
```

**WARNING:** Remember that a disabled user can have access for some minutes. The last request is successful, because the shipment API validates the token locally until `exp` (5 minutes maximum). If this risk is too high, use introspection for the important operations, or decrease the lifespan.

4. Set the account to on again for the subsequent scenarios:

```bash
curl -sS -X PUT $ADMIN/users/$USER_ID -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H 'Content-Type: application/json' -d '{"enabled": true}'
```

### Tell the applications about a logout

If a user logs out of one application, the other applications do not know it. Set a **Backchannel logout URL** for each confidential client. Keycloak then sends a signed logout token to this URL, and the application deletes its session. The URL must be available from the Keycloak container. Use the internal name, for example `http://my-app:8080/backchannel-logout`.

## Administration as code

Keep the realm configuration in Git, and use the Admin Console only to read data and to do tests. If you make changes by hand in production, you cannot do them again and you cannot do a review.

### Select a tool

| Tool | Use it for | Limits |
| --- | --- | --- |
| Realm file with `--import-realm` | Playground and automatic tests | It does not change a realm that exists. |
| `kcadm` | Single changes and small scripts | You must write the comparison with the current condition. |
| Admin REST API | Your own automation, for example HR processes | The client must have the scope `kc-admin-api`. |
| Terraform provider for Keycloak, or keycloak-config-cli | Test and production realms | One more tool. Make sure that its version is compatible with your Keycloak version. |

### Use the Admin REST API with a small set of rights

From version 26.8.2, the Admin REST API accepts only tokens that contain the scope `kc-admin-api` and the related audience. The roles are not sufficient. Old scripts get HTTP 401 after the upgrade, and the Keycloak log does not show the cause:

```bash
for scope in "" "-d scope=kc-admin-api"; do
  T=$(curl -sS $OIDC/token -u realm-automation:lab-only-automation-secret -d grant_type=client_credentials $scope | jq -r .access_token)
  jwt $T | jq -c '.[1] | {aud, scope}'
  curl -sS -o /dev/null -w 'HTTP %{http_code}\n' "$KC/admin/realms/logistics/users?max=1" -H "Authorization: Bearer $T"
done
```

To correct an old script, add the client scope `kc-admin-api` to its client. Do not disable the audience check with `--spi-admin--audience-check-enabled=false`.

The client `realm-automation` has only the roles `view-users`, `query-users` and `manage-users`. It cannot change clients:

```bash
curl -sS -w ' HTTP %{http_code}\n' $KC/admin/realms/logistics/clients -H "Authorization: Bearer $T"
```

**WARNING:** Do not use the user `admin` of the realm `master` in scripts. This user can change all realms. Make one service account for each automation, in the realm that it manages.

### Example: add a client with kcadm

A new team gets a web application. This command makes a client with safe settings:

```bash
kcadm config credentials --server http://localhost:8080 --realm master --user admin --password pass
kcadm create clients -r logistics -f - <<'EOF'
{
  "clientId": "returns-web",
  "publicClient": false,
  "standardFlowEnabled": true,
  "directAccessGrantsEnabled": false,
  "fullScopeAllowed": false,
  "redirectUris": ["https://returns.acme.example/login/callback"],
  "attributes": { "pkce.code.challenge.method": "S256" }
}
EOF
CID=$(kcadm get clients -r logistics -q clientId=returns-web --fields id --format csv --noquotes)
SCOPE_ID=$(kcadm get client-scopes -r logistics --fields id,name --format csv --noquotes | awk -F, '$2=="shipments" {print $1}')
kcadm update clients/$CID/default-client-scopes/$SCOPE_ID -r logistics
kcadm get clients/$CID/client-secret -r logistics --fields value --format csv --noquotes
```

### Export your changes

The database of the playground is in the container. Export the realm before you run `docker compose down`:

```bash
docker exec keycloak bash -c 'D=$(mktemp -d) && cp -r /opt/keycloak/data/h2 $D/ &&
  KC_HEALTH_ENABLED=false /opt/keycloak/bin/kc.sh export --db=dev-file \
  --db-url="jdbc:h2:file:$D/h2/keycloakdb;NON_KEYWORDS=VALUE" --dir /tmp/kc-export --realm logistics'
docker cp keycloak:/tmp/kc-export/. ./export
```

The command uses a copy of the database, because a server that operates locks the H2 file. The export contains the users, the password hashes, all client secrets and the private signing keys of the realm.

**CAUTION:** Use this procedure only in the lab. The export builds the server again in the container that operates. For a production system, stop all Keycloak nodes before an export.

To import the changes in a new container:

1. Make a copy of the initial file `data/keycloak/logistics-realm.json`. Before you commit to Git, put this initial file back, because the exported file contains private keys.
2. From the folder `export`, copy the files `logistics-realm.json` and `logistics-users-0.json` to `data/keycloak`.
3. Run `docker compose down`.
4. Run `docker compose up -d --wait`.

**WARNING:** Do not put an export file into Git. Remove the users and the secrets first. The function **Partial export** in the Admin Console replaces the client secrets with `**********`, but you cannot use it as a backup.

### Rotate the signing key without an interruption

1. Add a new key with a higher priority. Keycloak signs new tokens with it immediately:

```bash
kcadm create components -r logistics -s name=rsa-2027 -s providerId=rsa-generated \
  -s providerType=org.keycloak.keys.KeyProvider -s 'config.priority=["200"]' \
  -s 'config.enabled=["true"]' -s 'config.active=["true"]' -s 'config.keySize=["3072"]' -s 'config.algorithm=["RS256"]'
curl -sS $OIDC/certs | jq -c '.keys[] | {kid, use, alg}'
```

2. Set the old key to passive. Keycloak does not sign with it, but the APIs can continue to validate old tokens:

```bash
OLD=$(kcadm get components -r logistics -q type=org.keycloak.keys.KeyProvider | jq -r '.[] | select(.name=="rsa-generated").id')
kcadm update components/$OLD -r logistics -s 'config.active=["false"]'
```

3. Wait until all old tokens are expired. Access tokens expire after 5 minutes. But an application can send an old ID token at the logout. Thus, the minimum time is “SSO session max”.
4. Log in with kcadm again. Then delete the old key:

```text
kcadm config credentials --server http://localhost:8080 --realm master --user admin --password pass
OLD=$(kcadm get components -r logistics -q type=org.keycloak.keys.KeyProvider | jq -r '.[] | select(.name=="rsa-generated").id')
kcadm delete components/$OLD -r logistics
```

**CAUTION:** Do not delete the old key at step 1. All APIs then reject the tokens that users have at that time.

## Troubleshooting

The error text in the browser is short on purpose, because an attacker can also read it. The Keycloak log has the true cause. Always start there.

### The procedure

1. Find the step that has the error. Use the network view of the browser, or do the scenario with curl.

| Last correct step | Examine this |
| --- | --- |
| No login page | The authorization request: `client_id`, `redirect_uri`, `scope`, PKCE |
| Login page, but no redirect | User, password, OTP, cookies |
| Redirect with `error=` in the URL | Read `error_description` in the URL |
| Code, but no token | The token request: secret, `redirect_uri`, `code_verifier`, time |
| Token, but the API gives 401 or 403 | The claims `iss`, `aud`, `exp` and the roles |

2. Read the events in the log. Each login error has a type, an error and frequently a reason:

```bash
docker logs keycloak 2>&1 | grep 'type="' | tail -1     # the full event
events 5                                                # the short form, from lab.sh
```

The realm of the lab also keeps events for 7 days. You can read them in the Admin Console, under **Events**, or with this command:

```bash
kcadm get events -r logistics -q max=5 | jq -c '.[] | {type, error, clientId, details: .details.reason}'
```

3. Decode the token. Compare `iss`, `aud`, `azp`, `acr`, `exp` and the roles with the values that the API must have:

```bash
unset JAR
login shipment-spa http://localhost:5173/callback anna Lab-Passw0rd-anna openid
redeem shipment-spa http://localhost:5173/callback
jwt $AT | jq '.[1] | {iss, aud, azp, acr, resource_access, exp, now: now | floor}'
```

**WARNING:** Do not paste a production token into a web site to decode it. The token gives access until it expires. Use the function `jwt`.

4. Get an example of the token for one user. The password of the user is not necessary. In the Admin Console, this is **Clients > shipment-spa > Client scopes > Evaluate**:

```bash
CID=$(kcadm get clients -r logistics -q clientId=shipment-spa --fields id --format csv --noquotes)
USER_ID=$(kcadm get users -r logistics -q username=anna --fields id --format csv --noquotes)
kcadm get "clients/$CID/evaluate-scopes/generate-example-access-token" -r logistics \
  -q scope=openid -q userId=$USER_ID | jq '{aud, scope, resource_access}'
```

5. If the cause is not clear, increase the log level. Add this line to `compose.apps.yaml`, below `KC_HTTP_MANAGEMENT_SCHEME`:

```yaml
      KC_LOG_LEVEL: "INFO,org.keycloak.events:DEBUG,org.keycloak.protocol.oidc:DEBUG,org.keycloak.broker:DEBUG"
```

**CAUTION:** Before you do this, export your changes. Then do steps 1 and 2 of the import procedure in “Export your changes”. A new variable makes a new container, and the database in the old container is deleted. A restart of the old container does not use the new variable.

Run `docker compose up -d --wait`. Then log in with `kcadm` again.

With `org.keycloak.events:DEBUG`, the log also shows successful logins. Set the level back to `INFO` after the analysis, because debug logs can contain personal data.

### Error messages and corrections

**Login page and redirect**

| Message | Event error | Cause | Correction |
| --- | --- | --- | --- |
| `Invalid parameter: redirect_uri` | `invalid_redirect_uri` | The URI is not in the client. The scheme, the port or a final `/` is different. | Copy the value from the event into the client. |
| `Client not found.` | `client_not_found` | The client ID or the realm is incorrect. | Compare the URL with the client. |
| `Missing parameter: code_challenge_method` | `invalid_request` | The library does not send PKCE. | Set PKCE to on in the library. |
| `Invalid scopes: …` | `invalid_request` | The scope is not assigned to the client. | Add the client scope as default or optional. |
| `Invalid username or password.` | `invalid_user_credentials` | The password is incorrect. | Reset the password. |
| `Invalid username or password.` | `user_temporarily_disabled` | Brute force detection locked the user. The page does not tell this to the user. | Unlock the user. Refer to the command after these tables. |
| `Restart login cookie not found` | `cookie_not_found` | The login page was open for too long, or the browser blocks the cookies. | Start again from the application. Use HTTPS, and only one host name. |

**Token endpoint**

| Message | Cause | Correction |
| --- | --- | --- |
| `Code not valid` | The code is more than 60 seconds old, or the application used it two times. | Find a double request, for example a browser reload or a React effect that runs two times. |
| `PKCE verification failed: Code mismatch` | The application lost the `code_verifier`, or two logins operate at the same time. | Keep one verifier for each `state`. |
| `Incorrect redirect_uri` | The value is different from the value in the login request. | Use the same constant for the two requests. |
| `Invalid client or Invalid client credentials` | The secret is incorrect, or the client is public. | Compare the secret. Examine the authentication method. |
| `Maximum allowed refresh token reuse exceeded` | Two tabs, two processes or an attacker used the same token. | Refresh at one location only. |
| `Session not active` | Logout, idle time or a disabled user. | The user must log in again. |

**API**

| Message | Cause | Correction |
| --- | --- | --- |
| `Invalid issuer` | The API compares `iss` with the internal URL. | Use the public URL as the issuer. Use the internal URL only for the keys. |
| `Audience doesn't match` | The client does not have the client scope of the API, or the application sent the ID token. | Add the scope. Send the access token. |
| `cannot get the signing keys` | The API container uses `localhost` to get the keys. | Use `http://keycloak:8080/…/certs`. |
| 403, but the user has the role | The role is not in the token, because the client has no scope mapping. | Do step 4. Add the role to the client scope. |
| `The token is not yet valid (iat)` | The clocks are different. | Synchronize the clocks. Permit a small difference. |

**Playground**

| Message | Cause | Correction |
| --- | --- | --- |
| curl error 60, `unable to get local issuer certificate` | curl does not know the lab CA. | Run `source ./lab.sh` in the folder of the lab. |
| `Database may be already in use` | An export uses the database of the server that operates. | Use the command in “Export your changes”. |
| HTTP 401 from the Admin REST API, and no event | The token has no scope `kc-admin-api`. | Refer to “Administration as code”. |

**BFF (examine the log with `docker compose logs bff`)**

| Message | Cause | Correction |
| --- | --- | --- |
| `id_token nonce claim does not match the session nonce` | The refreshed ID token has no `nonce`. | Add the mapper of Scenario 2 to the client. |
| `email in id_token (…) isn't verified`, HTTP 500 | The user has `email_verified: false`. | Send a verification email to the user. |
| `Session doesn't have required client` after parallel requests | The session store does not lock the session. | Use Redis as the session store. |

If `kcadm` tells you that the session is not active, do step 6 of “Start the playground” again.

Unlock a user:

```bash
USER_ID=$(kcadm get users -r logistics -q username=viktor --fields id --format csv --noquotes)
kcadm get attack-detection/brute-force/users/$USER_ID -r logistics
kcadm delete attack-detection/brute-force/users/$USER_ID -r logistics
```

## Pitfalls that apply to all scenarios

These errors occur in many installations. Each scenario also has its own list.

### Security

| Pitfall | Effect | What to do |
| --- | --- | --- |
| Applications use the realm `master` | One error in an application gives access to all realms. | Use `master` only for administrators. |
| The Admin Console is available on the internet | Attackers can send passwords for the most important account. | Publish only `/realms/`, `/resources/` and `/.well-known/`. Block `/admin/` and `/realms/master/` at the public proxy, after you do the steps in “From playground to production”. |
| Administrators without MFA | One stolen password opens all applications. | Make OTP or a passkey mandatory in `master`. |
| The bootstrap administrator stays active | Its password is in the environment variables. | Make personal accounts. Then delete this user. |
| Brute force detection is off (default for new realms) | An attacker can send an unlimited number of passwords. | Set it to on. Use the temporary lock, because a permanent lock lets an attacker lock out all users. |
| Secrets in the realm file | Each person with access to Git can use the client. | Use environment placeholders such as `${BACKOFFICE_SECRET}`, or a signed JWT. |
| A user attribute gives permissions, and the user can change it | The user increases the permissions. | In the user profile, permit only administrators to change this attribute. |

### Maintenance

| Pitfall | Effect | What to do |
| --- | --- | --- |
| Patch releases are not installed | Version 26.8.4 alone corrects 18 security problems. | Do a test in the playground. Then update a maximum of 7 days after the release. |
| The upgrade notes are not read | Patch releases can also change the behavior. An example is `kc-admin-api` in 26.8.2. | Read [the upgrading guide](https://www.keycloak.org/docs/26.8.4/upgrading/) before each update. |
| The image tag is `latest` | A restart can start a new version and change the database. | Use a full version, for example `26.8.4`. |
| No database backup before an upgrade | Keycloak changes the database schema at the start. The old version cannot use the new schema. | Make a backup. Do a restore test. |
| Custom themes and Java extensions | They can stop after an upgrade. | Keep the number small. Do an automatic login test for each version. |
| Realm export as a backup | The export contains no events and no sessions, and it is not consistent if the server operates. | Make a backup of the database. |

### Practical use

| Pitfall | Effect | What to do |
| --- | --- | --- |
| One realm for each application | There is no single sign-on, and you must do each change many times. | Use one realm for each group of users. Applications are clients. |
| All data in the token | The token becomes larger than the header limit of proxies (HTTP 431). | Put only an identifier and roles into the token. Get other data from an API. |
| Business permissions in Keycloak roles | Thousands of roles, such as `edit-shipment-1001`. | Keycloak contains general roles. The application makes decisions about single objects. |
| Offline tokens for all users | Old sessions stay in the database for a long time. | Assign `offline_access` only to the clients that must have it. |
| The email server is not tested | Password reset and email verification do not operate. | Do a test in **Realm settings > Email**. |

## From playground to production

The playground compose file is not safe for production. The differences are development mode, the H2 database, the public passwords and the open Admin Console.

### Make an image

This `Containerfile` does the build step one time. Thus, the container starts faster, and nobody can change the build options later:

```dockerfile
FROM quay.io/keycloak/keycloak:26.8.4 AS builder
ENV KC_DB=postgres KC_HEALTH_ENABLED=true KC_METRICS_ENABLED=true
RUN /opt/keycloak/bin/kc.sh build

FROM quay.io/keycloak/keycloak:26.8.4
COPY --from=builder /opt/keycloak/ /opt/keycloak/
ENTRYPOINT ["/opt/keycloak/bin/kc.sh"]
CMD ["start", "--optimized"]
```

### Runtime configuration behind a reverse proxy

```yaml
    environment:
      KC_DB_URL: jdbc:postgresql://db:5432/keycloak
      KC_DB_USERNAME: keycloak
      KC_DB_PASSWORD: ${KC_DB_PASSWORD:?}
      KC_HOSTNAME: https://id.acme.example
      KC_HOSTNAME_ADMIN: https://id-admin.internal.acme.example
      KC_HOSTNAME_BACKCHANNEL_DYNAMIC: "true"
      KC_HTTP_ENABLED: "true"
      KC_PROXY_HEADERS: xforwarded
      KC_PROXY_TRUSTED_ADDRESSES: 10.0.10.5,10.0.20.5   # public proxy, internal proxy
      KC_LOG_CONSOLE_OUTPUT: json
```

**WARNING:** Set `KC_PROXY_TRUSTED_ADDRESSES` to the addresses of your public proxy and your internal proxy. Make sure that each proxy overwrites the `X-Forwarded-*` headers. If it does not, an attacker can send an incorrect IP address, and brute force detection and the audit log become unreliable.

`KC_HTTP_ENABLED` is correct only if the proxy terminates TLS and the network between the proxy and Keycloak is safe. If it is not, use HTTPS also for this connection.

### Make the first administrator

A new production system has no administrator. Also, the Admin Console uses the public address for its login. The option `KC_HOSTNAME_ADMIN` does not change this, and it does not block the console on the public address. Do these steps in this sequence, before you open the public address.

1. Make a temporary administrator in the database:

```text
kc.sh bootstrap-admin user --optimized --username recovery --password:env RECOVERY_PASSWORD
```

Use `--optimized` with the image of this guide. Without it, the command builds the server again and does not use PostgreSQL. Set the variable RECOVERY\_PASSWORD in each container that uses it. Remove the variable after step 7.

2. Start Keycloak.
3. In the container, set the login address of the realm `master` to the internal address:

```text
/opt/keycloak/bin/kcadm.sh config credentials --server http://localhost:8080 --realm master --user recovery --password "$RECOVERY_PASSWORD"
/opt/keycloak/bin/kcadm.sh update realms/master -s 'attributes.frontendUrl=https://id-admin.internal.acme.example'
```

4. On the internal proxy, publish `/admin/`, `/realms/master/` and `/resources/`.
5. Log in to the Admin Console at the internal address.
6. Make a personal account with MFA for each administrator.
7. Delete the temporary administrator.
8. On the public proxy, block `/admin/` and `/realms/master/`. Then open the public address.

**CAUTION:** If you block `/realms/master/` before step 3, no administrator can log in to the console.

### Checklist before the first user

- [ ] The version is the newest patch release, and the image has a full version number.
- [ ] The command is `start --optimized`, not `start-dev`.
- [ ] PostgreSQL has a backup, and a restore test was successful.
- [ ] The public proxy publishes only `/realms/`, `/resources/` and `/.well-known/`, without `/realms/master/`.
- [ ] The ports for health and metrics (9000) are available only in the internal network.
- [ ] Personal administrators with MFA exist. The bootstrap administrator is deleted.
- [ ] Brute force detection and events are on. The logs go to your central log system.
- [ ] No client has a wildcard redirect URI, the password grant or the implicit flow.
- [ ] Each API validates `iss`, `aud`, `exp` and the signature. An automatic test makes sure that a token for a different API gets HTTP 401.
- [ ] The realm configuration comes from Git.
- [ ] A test user logs in each minute, and an alarm starts if the login has an error.

### If you lose administrator access

Stop all Keycloak nodes. Then make a temporary administrator with this command. Start Keycloak again after the command:

```text
kc.sh bootstrap-admin user --optimized --username recovery --password:env RECOVERY_PASSWORD
```

1. Log in as `recovery`.
2. Correct the account of the administrator.
3. Delete the user `recovery`.

## Test status and sources

The commands of this guide ran successfully on Keycloak 26.8.3 and 26.8.4 on 25 December 2026. The table shows what was tested and what was not.

| Item | Status |
| --- | --- |
| All `bash` blocks, the realm files, the sample APIs and oauth2-proxy 7.13.0 | Tested with the official Keycloak archive and the same start options, on Linux. The docker commands were simulated with a shell function. The docker compose commands were not run. |
| Compose files | The syntax is validated. The containers were not started, because the test system had no Docker service. |
| Production options | Tested with PostgreSQL 16. The image build was not tested. |
| Code examples for `keycloak-js`, Spring, AppAuth and Kubernetes | Not tested |
| Steps in the Admin Console | Compared with the source code of version 26.8.4, but not done by hand |

Sources:

- [Keycloak 26.8.4 release notes](https://www.keycloak.org/2026/12/keycloak-2684-released)
- [Upgrading guide 26.8.4](https://www.keycloak.org/docs/26.8.4/upgrading/)
- [Server administration guide](https://www.keycloak.org/docs/latest/server_admin/)
- [Host name configuration](https://www.keycloak.org/server/hostname)
- [Reverse proxy configuration](https://www.keycloak.org/server/reverseproxy)
- [Container guide](https://www.keycloak.org/server/containers)
- [Token exchange](https://www.keycloak.org/securing-apps/token-exchange)
- [DPoP](https://www.keycloak.org/securing-apps/dpop)

# Lab files

This tab contains all files of the lab kit. Use it only if you do not have `keycloak-lab.zip`. All passwords and secrets are for the lab. Do not use them in a different system.

1. Make the folders:

```bash
mkdir -p keycloak-lab/{api,bff,keys,pki} keycloak-lab/data/{keycloak,keycloak-certs}
cd keycloak-lab
```

2. Copy each file from this tab into the folder. The heading gives the path of the file.

## compose.yaml

```yaml
services:
  keycloak:
    image: quay.io/keycloak/keycloak:26.8.3
    container_name: keycloak
    command: start-dev --import-realm
      --https-certificate-file=/opt/keycloak/certs/server.crt
      --https-certificate-key-file=/opt/keycloak/certs/server.key
      --hostname=https://localhost:18443
      --hostname-backchannel-dynamic=true
    environment:
      KC_BOOTSTRAP_ADMIN_USERNAME: admin
      KC_BOOTSTRAP_ADMIN_PASSWORD: pass
    ports:
      - "127.0.0.1:18080:8080"
      - "127.0.0.1:18443:8443"
    restart: unless-stopped
    volumes:
      - ./data/keycloak:/opt/keycloak/data/import
      - ./data/keycloak-certs:/opt/keycloak/certs
```

## compose.apps.yaml

```yaml
# Adds a health check, two sample APIs, a backend-for-frontend (BFF) and Redis to compose.yaml.
services:
  keycloak:
    environment:
      KC_HEALTH_ENABLED: "true"
      KC_HTTP_MANAGEMENT_SCHEME: http
    healthcheck:
      # The Keycloak image has no curl. This test uses only bash.
      test:
        - CMD
        - bash
        - -c
        - >-
          exec 3<>/dev/tcp/127.0.0.1/9000;
          printf 'GET /health/ready HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n' >&3;
          read -r protocol status rest <&3; [[ $$status == 200 ]]
      interval: 10s
      timeout: 5s
      retries: 30
      start_period: 60s

  shipment-api:
    build: ./api
    environment:
      ISSUER: https://localhost:18443/realms/logistics
      KC_BACKEND: http://keycloak:8080/realms/logistics
      AUDIENCE: shipment-api
      CLIENT_SECRET: lab-only-shipment-api-secret
      BILLING_URL: http://billing-api:9000
      PUBLIC_URL: http://localhost:19001
      CORS_ORIGIN: http://localhost:5173
    ports: ["127.0.0.1:19001:9000"]
    depends_on: { keycloak: { condition: service_healthy } }

  billing-api:
    build: ./api
    environment:
      ISSUER: https://localhost:18443/realms/logistics
      KC_BACKEND: http://keycloak:8080/realms/logistics
      AUDIENCE: billing-api
      PUBLIC_URL: http://localhost:19002
    ports: ["127.0.0.1:19002:9000"]
    depends_on: { keycloak: { condition: service_healthy } }

  bff:
    image: quay.io/oauth2-proxy/oauth2-proxy:v7.13.0
    command:
      - --alpha-config=/etc/bff/alpha.yaml
      - --redirect-url=http://localhost:4180/oauth2/callback
      - --email-domain=*
      - --cookie-secret=${BFF_COOKIE_SECRET:?Run setup.sh first}
      - --cookie-secure=false          # Playground only. Use true with HTTPS.
      - --cookie-samesite=lax
      - --cookie-refresh=4m            # Less than the access token lifespan (5 min)
      - --cookie-expire=8h
      - --session-store-type=redis
      - --redis-connection-url=redis://redis:6379
      - --skip-provider-button=true
      - --api-route=^/api/             # Send 401, not a redirect, to API calls
      - --whitelist-domain=localhost:18443
    volumes:
      - ./bff/alpha.yaml:/etc/bff/alpha.yaml:ro
    ports: ["127.0.0.1:4180:4180"]
    depends_on: { keycloak: { condition: service_healthy }, redis: { condition: service_healthy } }

  redis:
    # Keeps the BFF sessions and locks them during a token refresh
    image: redis:7.4-alpine
    command: ["redis-server", "--save", "", "--appendonly", "no"]
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 5s
      timeout: 3s
      retries: 10
```

## setup.sh

```bash
#!/usr/bin/env bash
# Makes the lab CA, the server certificate and the .env file. You can run it again safely.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p pki keys data/keycloak data/keycloak-certs
CERTS=data/keycloak-certs

if [ -f $CERTS/server.crt ] && [ ! -f pki/ca.crt ]; then
  echo "You have your own server certificate. Do these two steps, then run setup.sh again:"
  echo "1. Copy its CA certificate to pki/ca.crt."
  echo "2. Make sure that the user ID 1000 can read $CERTS/server.key."
  exit 1
fi

if [ ! -f $CERTS/server.crt ]; then
  openssl req -x509 -newkey rsa:3072 -nodes -days 365 -sha256 \
    -subj "/CN=Keycloak Lab CA" -keyout pki/ca.key -out pki/ca.crt
  openssl req -newkey rsa:3072 -nodes -subj "/CN=localhost" \
    -keyout $CERTS/server.key -out pki/server.csr
  printf 'subjectAltName=DNS:localhost,DNS:keycloak,IP:127.0.0.1\nextendedKeyUsage=serverAuth\n' > pki/server.ext
  openssl x509 -req -in pki/server.csr -CA pki/ca.crt -CAkey pki/ca.key -CAcreateserial \
    -days 365 -sha256 -extfile pki/server.ext -out $CERTS/server.crt
  # The container user has the user ID 1000. It must be able to read this lab key.
  chmod 644 $CERTS/server.key
fi

touch .env
[ -z "$(tail -c1 .env)" ] || echo >> .env     # add a missing line break
grep -q '^COMPOSE_FILE=' .env || echo 'COMPOSE_FILE=compose.yaml:compose.apps.yaml' >> .env
grep -q '^BFF_COOKIE_SECRET=' .env || echo "BFF_COOKIE_SECRET=$(openssl rand -hex 16)" >> .env
echo "Setup is completed. Next command: docker compose up -d --build --wait"
```

## .gitignore

```text
# Keys, tokens and secrets of the lab. Never put them into Git.
.env
pki/
keys/
export/
data/keycloak-certs/
login.html
*tokens*.json
exchanged.json
device.json
par.json
# User files from a full export (password hashes).
# An exported logistics-realm.json contains private keys and client secrets. Do not commit it.
data/keycloak/*-users-*.json
```

## bff/alpha.yaml

```yaml
# oauth2-proxy structured configuration. The browser gets only a session cookie.
upstreamConfig:
  upstreams:
    - id: shipment-api
      path: ^/api/(.*)$
      rewriteTarget: /$1
      uri: http://shipment-api:9000
    - id: backoffice           # put the URL of your own web application here
      path: /
      static: true
      staticCode: 200
injectRequestHeaders:          # applies to ALL upstreams with a uri
  - name: Authorization
    values:
      - claim: access_token
        prefix: "Bearer "
server:
  bindAddress: 0.0.0.0:4180
providers:
  - id: keycloak
    provider: oidc
    clientID: backoffice-web
    clientSecret: lab-only-backoffice-secret
    scope: openid profile email
    code_challenge_method: S256
    loginURL: https://localhost:18443/realms/logistics/protocol/openid-connect/auth
    redeemURL: http://keycloak:8080/realms/logistics/protocol/openid-connect/token
    backendLogoutURL: http://keycloak:8080/realms/logistics/protocol/openid-connect/logout?id_token_hint={id_token}
    oidcConfig:
      issuerURL: https://localhost:18443/realms/logistics
      skipDiscovery: true
      jwksURL: http://keycloak:8080/realms/logistics/protocol/openid-connect/certs
      emailClaim: email
      audienceClaims: [aud]
```

## api/Dockerfile

```dockerfile
FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
USER 65534
# One worker: the DPoP replay list is in memory
CMD ["gunicorn", "--bind", "0.0.0.0:9000", "--workers", "1", "--threads", "8", "--access-logfile", "-", "app:app"]
```

## api/requirements.txt

```text
flask==3.1.3
pyjwt[crypto]==2.15.0
requests==2.34.2
gunicorn==23.0.0
```

## data/keycloak/partner-realm.json

```json
{
  "realm": "partner",
  "enabled": true,
  "displayName": "Partner Carrier (simulated external identity provider)",
  "sslRequired": "external",
  "clients": [
    {
      "clientId": "acme-logistics",
      "publicClient": false,
      "clientAuthenticatorType": "client-secret",
      "secret": "lab-only-broker-secret",
      "standardFlowEnabled": true,
      "directAccessGrantsEnabled": false,
      "fullScopeAllowed": false,
      "redirectUris": ["https://localhost:18443/realms/logistics/broker/partner/endpoint"],
      "attributes": {
        "pkce.code.challenge.method": "S256",
        "post.logout.redirect.uris": "https://localhost:18443/realms/logistics/broker/partner/endpoint/logout_response"
      },
      "protocolMappers": [
        { "name": "groups", "protocol": "openid-connect", "protocolMapper": "oidc-group-membership-mapper",
          "config": { "claim.name": "groups", "full.path": "false", "id.token.claim": "true", "access.token.claim": "false", "userinfo.token.claim": "true" } }
      ]
    }
  ],
  "groups": [{ "name": "carrier-agents" }],
  "users": [
    {
      "id": "44444444-4444-4444-8444-444444444444", "username": "pia", "enabled": true, "email": "pia@partner.example", "emailVerified": true,
      "firstName": "Pia", "lastName": "Partner",
      "credentials": [{ "type": "password", "value": "Lab-Passw0rd-pia", "temporary": false }],
      "groups": ["carrier-agents"]
    }
  ]
}
```

## lab.sh

```bash
# lab.sh - helper functions for the lab. Use bash: source ./lab.sh
export KC=https://localhost:18443
export REALM=logistics
export OIDC=$KC/realms/$REALM/protocol/openid-connect
export CURL_CA_BUNDLE=$PWD/pki/ca.crt

# Admin CLI in the container. "-i" is used only when data comes from a pipe or a file.
kcadm() {
  if [ -t 0 ]; then docker exec keycloak /opt/keycloak/bin/kcadm.sh "$@"
  else docker exec -i keycloak /opt/keycloak/bin/kcadm.sh "$@"; fi
}

# stdin -> base64url without padding
b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }

# Show the header and the claims of a JWT. This does NOT validate the token.
jwt() { printf '%s' "$1" | jq -R 'split(".")[0:2] | map(gsub("-";"+") | gsub("_";"/") | @base64d | fromjson)'; }

# Make a PKCE pair: $VERIFIER and $CHALLENGE
pkce() {
  VERIFIER=$(openssl rand 32 | b64url)
  CHALLENGE=$(printf '%s' "$VERIFIER" | openssl dgst -sha256 -binary | b64url)
}

# Print the URL of the form in an HTML page from stdin
form_action() { grep -oE '<form[^>]*action="[^"]+"' | head -1 | sed -E 's/.*action="([^"]+)"/\1/; s/&amp;/\&/g'; }

# Print one query parameter from a URL: query_param code "$URL"
query_param() { printf '%s' "$2" | sed -nE "s/.*[?&#]$1=([^&#]*).*/\1/p"; }

# Do the work of a browser: keep the cookies and obey the redirects that stay in Keycloak.
# browse URL [curl arguments]. Results: $PAGE (HTML) and $LOCATION (redirect to the application).
browse() {
  local url=$1; shift
  JAR=${JAR:-$(mktemp)}; HEADERS=${HEADERS:-$(mktemp)}
  PAGE=$(curl -sS -b "$JAR" -c "$JAR" -D "$HEADERS" "$url" "$@")
  LOCATION=$(sed -nE 's/^[Ll]ocation: ([^[:space:]]*).*/\1/p' "$HEADERS")
  while [[ $LOCATION == "$KC"/* ]]; do
    PAGE=$(curl -sS -b "$JAR" -c "$JAR" -D "$HEADERS" "$LOCATION")
    LOCATION=$(sed -nE 's/^[Ll]ocation: ([^[:space:]]*).*/\1/p' "$HEADERS")
  done
}

# Send the form on $PAGE: submit field=value ...
# As a browser does, it also sends the hidden fields of the first form.
submit() {
  local action args=() f form name; action=$(printf '%s' "$PAGE" | form_action)
  [[ $action == /* ]] && action=$KC$action
  form=$(printf '%s' "$PAGE" | tr '\n' ' ' | sed -E 's/<\/form>.*//')
  while read -r f; do
    name=$(sed -nE 's/.* name="([^"]+)".*/\1/p' <<<"$f")
    [[ -n $name && " $* " != *" $name="* ]] && args+=(--data-urlencode "$name=$(sed -nE 's/.* value="([^"]*)".*/\1/p' <<<"$f")")
  done < <(grep -oE '<input[^>]*type="hidden"[^>]*>' <<<"$form")
  for f in "$@"; do args+=(--data-urlencode "$f"); done
  browse "$action" "${args[@]}"
}

# Do a full login. Results: $CODE, $VERIFIER, $LOCATION.
# login CLIENT_ID REDIRECT_URI USERNAME PASSWORD "SCOPES" [more curl arguments for the authorization request]
# To start as a new browser, do "unset JAR" first.
login() {
  local client=$1 redirect=$2 user=$3 pass=$4 scope=$5; shift 5
  pkce; STATE=$(openssl rand -hex 16); NONCE=$(openssl rand -hex 16)
  browse "$OIDC/auth" -G -d response_type=code -d client_id="$client" -d state="$STATE" -d nonce="$NONCE" \
    -d code_challenge="$CHALLENGE" -d code_challenge_method=S256 \
    --data-urlencode redirect_uri="$redirect" --data-urlencode scope="$scope" "$@"
  [[ -z $LOCATION && $PAGE == *'name="username"'* ]] && submit username="$user" password="$pass"
  got_code
}

# Read the code from $LOCATION
got_code() {
  CODE=$(query_param code "$LOCATION")
  if [ -n "$CODE" ]; then echo "Login OK, code received"
  elif [ -n "$LOCATION" ]; then echo "No code. Redirect: $LOCATION"
  else
    echo "No code. Keycloak shows a page. Fields: $(printf '%s' "$PAGE" | grep -oE '<input[^>]*name="[^"]+"' | sed -E 's/.*name="([^"]+)"/\1/' | paste -sd' ' -)"
    printf '%s' "$PAGE" | page_error
  fi
}

# Get the tokens for $CODE: redeem CLIENT_ID REDIRECT_URI [more curl arguments]. Results: $TOKENS, $AT, $RT, $IDT.
redeem() {
  local client=$1 redirect=$2; shift 2
  TOKENS=$(curl -sS "$OIDC/token" -d grant_type=authorization_code -d client_id="$client" \
    -d code="$CODE" -d code_verifier="$VERIFIER" --data-urlencode redirect_uri="$redirect" "$@")
  AT=$(jq -r '.access_token // empty' <<<"$TOKENS"); RT=$(jq -r '.refresh_token // empty' <<<"$TOKENS")
  IDT=$(jq -r '.id_token // empty' <<<"$TOKENS")
  [ -n "$AT" ] && echo "Tokens received" || printf '%s\n' "$TOKENS"
}

# Print the TOTP code for a secret text (HMAC-SHA1, 6 digits, 30 seconds)
totp() {
  local count hash offset; count=$(printf '%016x' $(( $(date +%s) / 30 )))
  hash=$(printf '%s' "$count" | unhex | openssl dgst -sha1 -hmac "$1" | sed 's/^.*= //')
  offset=$(( 16#${hash:39:1} * 2 ))
  printf '%06d' $(( (16#${hash:$offset:8} & 0x7fffffff) % 1000000 ))
}

# stdin (hex text) -> binary
unhex() { local h; h=$(tr -d ' \n'); printf "$(printf '%s' "$h" | sed 's/../\\x&/g')"; }

# Print the public JWK of an RSA private key file
public_jwk() {
  local n; n=$(openssl rsa -in "$1" -noout -modulus 2>/dev/null | sed 's/^Modulus=//' | unhex | b64url)
  jq -cn --arg n "$n" '{e:"AQAB",kty:"RSA",n:$n}'
}

# Print the RFC 7638 thumbprint of a JWK
thumbprint() { printf '%s' "$1" | jq -cjS '{e,kty,n}' | openssl dgst -sha256 -binary | b64url; }

# Sign a JWT with RS256: sign_jwt KEY_FILE HEADER_JSON CLAIMS_JSON
sign_jwt() {
  local head body sig
  head=$(printf '%s' "$2" | b64url); body=$(printf '%s' "$3" | b64url)
  sig=$(printf '%s' "$head.$body" | openssl dgst -sha256 -sign "$1" | b64url)
  printf '%s.%s.%s' "$head" "$body" "$sig"
}

# Print a DPoP proof (RFC 9449): dpop KEY_FILE METHOD URL [ACCESS_TOKEN]
dpop() {
  local jwk ath='' ; jwk=$(public_jwk "$1")
  [ -n "$4" ] && ath=",\"ath\":\"$(printf '%s' "$4" | openssl dgst -sha256 -binary | b64url)\""
  sign_jwt "$1" "{\"typ\":\"dpop+jwt\",\"alg\":\"RS256\",\"jwk\":$jwk}" \
    "{\"jti\":\"$(openssl rand -hex 16)\",\"htm\":\"$2\",\"htu\":\"$3\",\"iat\":$(date +%s)$ath}"
}

# Print the error text of a Keycloak HTML page from stdin
page_error() {
  tr '\n' ' ' | grep -oE '(kc-error-message|input-error|pf-v5-c-alert__title)[^<]*(<[^>]*>[^<]*){1,4}' |
    sed -E 's/<[^>]*>/ /g; s/^[^>]*>//; s/ +/ /g; s/^ //; s/ $//' | grep -v '^$' | head -1
}

# Print the last events from the Keycloak log, one event on each line: events [NUMBER]
events() {
  docker logs keycloak 2>&1 | grep 'type="' | tail -n "${1:-5}" | while read -r line; do
    grep -oE '\b(type|clientId|error|reason)="[^"]*"' <<<"$line" | paste -sd' ' -
  done
}
```

## api/app.py

```python
"""Sample API for the lab. One program, two services: shipment-api and billing-api."""
import base64, hashlib, os, time
from urllib.parse import quote
import jwt, requests
from flask import Flask, g, jsonify, request

ISSUER   = os.environ["ISSUER"]        # public issuer, the same text as "iss" in the token
BACKEND  = os.environ["KC_BACKEND"]    # Keycloak realm URL that this container can get to
AUDIENCE = os.environ["AUDIENCE"]      # client ID of this API
SECRET   = os.environ.get("CLIENT_SECRET", "")
BILLING  = os.environ.get("BILLING_URL", "")
PUBLIC   = os.environ["PUBLIC_URL"]    # URL that the callers use, necessary for DPoP
ORIGIN   = os.environ.get("CORS_ORIGIN", "")  # browser application that can call this API directly
TOKEN_URL = f"{BACKEND}/protocol/openid-connect/token"

jwks = jwt.PyJWKClient(f"{BACKEND}/protocol/openid-connect/certs", cache_keys=True, lifespan=300)
app = Flask(__name__)
seen_proofs = {}                       # jti -> expiry. Use a shared store if you have more than one replica.


class AuthError(Exception):
    def __init__(self, status, error, text, extra=""):
        self.status, self.error, self.text, self.extra = status, error, text, extra


@app.errorhandler(AuthError)
def auth_error(e):
    app.logger.warning("access denied: %s %s", e.error, e.text)
    response = jsonify(error=e.error, error_description=e.text)
    response.status_code = e.status
    response.headers["WWW-Authenticate"] = f'Bearer error="{e.error}", error_description="{e.text}"{e.extra}'
    return response


@app.after_request
def cors(response):
    if ORIGIN and request.headers.get("Origin") == ORIGIN:
        response.headers["Access-Control-Allow-Origin"] = ORIGIN
        response.headers["Access-Control-Allow-Headers"] = "Authorization, Content-Type, DPoP"
        response.headers["Access-Control-Expose-Headers"] = "WWW-Authenticate"
        response.headers["Vary"] = "Origin"
    return response


def b64url(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


class ProofError(Exception):
    """A DPoP proof that is not correct. The text is always a fixed text."""


def must(condition, text):
    if not condition:
        raise ProofError(text)


def check_dpop(access_token, claims):
    """RFC 9449: the caller must prove that it has the private key."""
    proof = request.headers.get("DPoP")
    if not proof:
        raise AuthError(401, "invalid_token", "this token needs a DPoP proof")
    try:
        header = jwt.get_unverified_header(proof)
        must(header.get("typ") == "dpop+jwt" and header.get("alg") in ("RS256", "PS256", "ES256"), "incorrect typ or alg")
        key = jwt.PyJWK(header["jwk"], algorithm=header["alg"])
        body = jwt.decode(proof, key.key, algorithms=[header["alg"]], options={"require": ["iat", "jti"]})
        names = {"RSA": ("e", "kty", "n"), "EC": ("crv", "kty", "x", "y")}[header["jwk"]["kty"]]
        text = "{" + ",".join(f'"{n}":"{header["jwk"][n]}"' for n in names) + "}"
        now = time.time()
        for jti in [j for j, end in seen_proofs.items() if end < now]:
            del seen_proofs[jti]
        must(b64url(hashlib.sha256(text.encode()).digest()) == claims["cnf"]["jkt"], "different key")
        must(body["htm"] == request.method, "different method")
        must(body["htu"] == PUBLIC + request.path, "different URL")
        must(body["ath"] == b64url(hashlib.sha256(access_token.encode()).digest()), "different token")
        must(abs(now - body["iat"]) < 60, "old proof")
        must(body["jti"] not in seen_proofs, "proof used before")
        seen_proofs[body["jti"]] = now + 120
    except ProofError as e:
        raise AuthError(401, "invalid_dpop_proof", str(e))
    except Exception as e:
        app.logger.warning("DPoP proof: %r", e)
        raise AuthError(401, "invalid_dpop_proof", "the proof is not valid")


def authenticate(role, acr=None):
    scheme, _, token = request.headers.get("Authorization", "").partition(" ")
    if scheme.lower() not in ("bearer", "dpop") or not token:
        raise AuthError(401, "invalid_request", "no access token")
    try:
        key = jwks.get_signing_key_from_jwt(token)
        claims = jwt.decode(token, key.key, algorithms=["RS256"], audience=AUDIENCE, issuer=ISSUER, leeway=10,
                            options={"require": ["exp", "iat", "iss", "aud", "sub"]})
    except jwt.PyJWKClientConnectionError as e:
        app.logger.error("cannot get the JWKS: %s", e)
        raise AuthError(503, "temporarily_unavailable", "cannot get the signing keys")
    except (jwt.ExpiredSignatureError, jwt.InvalidAudienceError, jwt.InvalidIssuerError, jwt.ImmatureSignatureError) as e:
        raise AuthError(401, "invalid_token", str(e))        # fixed texts, safe to send
    except (jwt.PyJWTError, ValueError) as e:
        app.logger.warning("token: %r", e)                   # can contain text from the attacker: only for the log
        raise AuthError(401, "invalid_token", "the token is not valid")
    if claims.get("typ") not in ("Bearer", "DPoP"):
        raise AuthError(401, "invalid_token", "this is not an access token")
    if "cnf" in claims:
        if scheme.lower() != "dpop":
            raise AuthError(401, "invalid_token", "this token needs the DPoP scheme and a proof")
        check_dpop(token, claims)
    elif scheme.lower() == "dpop":
        raise AuthError(401, "invalid_token", "this token has no DPoP key")
    if role not in claims.get("resource_access", {}).get(AUDIENCE, {}).get("roles", []):
        raise AuthError(403, "insufficient_scope", f"role {role} is necessary")
    if acr and claims.get("acr") != acr:
        raise AuthError(401, "insufficient_user_authentication", "a higher authentication level is necessary",
                        f', acr_values="{acr}"')
    g.token, g.claims = token, claims
    return claims


@app.get("/healthz")
def healthz():
    return "ok"


if AUDIENCE == "shipment-api":
    @app.get("/shipments")
    def shipments():
        c = authenticate("shipment-viewer")
        return jsonify(user=c.get("preferred_username"), client=c["azp"], shipments=[{"id": "S-1001", "status": "in transit"}])

    @app.post("/shipments/<sid>/dispatch")
    def dispatch(sid):
        c = authenticate("shipment-dispatcher")
        return jsonify(id=sid, status="dispatched", by=c.get("preferred_username"))

    @app.get("/shipments/<sid>/invoice")
    def shipment_invoice(sid):
        """Exchange the token of the user for a token that is only for billing-api."""
        authenticate("shipment-viewer")
        r = requests.post(TOKEN_URL, auth=(AUDIENCE, SECRET), timeout=5, data={
            "grant_type": "urn:ietf:params:oauth:grant-type:token-exchange",
            "subject_token": g.token,
            "subject_token_type": "urn:ietf:params:oauth:token-type:access_token",
            "scope": "invoices", "audience": "billing-api"})
        if not r.ok:
            app.logger.error("token exchange error: %s", r.text)
            return jsonify(error="token_exchange_failed"), 502
        r = requests.get(f"{BILLING}/invoices/{quote(sid, safe='')}", timeout=5, headers={"Authorization": "Bearer " + r.json()["access_token"]})
        return r.content, r.status_code, {"Content-Type": "application/json"}

if AUDIENCE == "billing-api":
    @app.get("/invoices/<iid>")
    def invoice(iid):
        c = authenticate("invoice-reader")
        return jsonify(id=iid, amount="1200.00 EUR", subject=c.get("preferred_username") or c["sub"], called_by=c["azp"])

    @app.post("/invoices/<iid>/approve")
    def approve(iid):
        c = authenticate("invoice-approver", acr="mfa")
        return jsonify(id=iid, status="approved", by=c.get("preferred_username"), acr=c["acr"])
```

## data/keycloak/logistics-realm.json

```json
{
  "realm": "logistics",
  "enabled": true,
  "displayName": "Acme Logistics",
  "sslRequired": "external",
  "registrationAllowed": false,
  "loginWithEmailAllowed": true,
  "duplicateEmailsAllowed": false,
  "bruteForceProtected": true,
  "failureFactor": 5,
  "passwordPolicy": "length(12) and notUsername and notEmail",
  "accessTokenLifespan": 300,
  "ssoSessionIdleTimeout": 1800,
  "ssoSessionMaxLifespan": 36000,
  "revokeRefreshToken": true,
  "refreshTokenMaxReuse": 0,
  "eventsEnabled": true,
  "eventsExpiration": 604800,
  "adminEventsEnabled": true,
  "adminEventsDetailsEnabled": true,
  "attributes": {
    "CreateDefaultClientScopes": "true",
    "acr.loa.map": "{\"pwd\":1,\"mfa\":2}"
  },
  "roles": {
    "client": {
      "shipment-api": [
        { "name": "shipment-viewer" },
        { "name": "shipment-dispatcher", "composite": true,
          "composites": { "client": { "shipment-api": ["shipment-viewer"] } } }
      ],
      "billing-api": [
        { "name": "invoice-reader" },
        { "name": "invoice-approver", "composite": true,
          "composites": { "client": { "billing-api": ["invoice-reader"] } } }
      ]
    }
  },
  "clientScopes": [
    {
      "name": "shipments",
      "description": "Access to the shipment API",
      "protocol": "openid-connect",
      "attributes": { "include.in.token.scope": "true", "display.on.consent.screen": "true" },
      "protocolMappers": [
        { "name": "aud-shipment-api", "protocol": "openid-connect", "protocolMapper": "oidc-audience-mapper",
          "config": { "included.client.audience": "shipment-api", "access.token.claim": "true", "id.token.claim": "false", "introspection.token.claim": "true" } }
      ]
    },
    {
      "name": "invoices",
      "description": "Access to the billing API",
      "protocol": "openid-connect",
      "attributes": { "include.in.token.scope": "true", "display.on.consent.screen": "true" },
      "protocolMappers": [
        { "name": "aud-billing-api", "protocol": "openid-connect", "protocolMapper": "oidc-audience-mapper",
          "config": { "included.client.audience": "billing-api", "access.token.claim": "true", "id.token.claim": "false", "introspection.token.claim": "true" } }
      ]
    }
  ],
  "clientScopeMappings": {
    "shipment-api": [
      { "clientScope": "shipments", "roles": ["shipment-viewer", "shipment-dispatcher"] }
    ],
    "billing-api": [
      { "clientScope": "invoices", "roles": ["invoice-reader", "invoice-approver"] }
    ],
    "realm-management": [
      { "client": "realm-automation", "roles": ["view-users", "query-users", "manage-users"] }
    ]
  },
  "clients": [
    {
      "clientId": "shipment-spa",
      "description": "Scenario 1: browser application or mobile application",
      "publicClient": true,
      "standardFlowEnabled": true,
      "directAccessGrantsEnabled": false,
      "implicitFlowEnabled": false,
      "fullScopeAllowed": false,
      "redirectUris": ["http://localhost:5173/callback"],
      "webOrigins": ["http://localhost:5173"],
      "attributes": {
        "pkce.code.challenge.method": "S256",
        "post.logout.redirect.uris": "http://localhost:5173/"
      },
      "defaultClientScopes": ["basic", "acr", "roles", "web-origins", "profile", "email", "shipments"],
      "optionalClientScopes": ["offline_access"]
    },
    {
      "clientId": "backoffice-web",
      "description": "Scenario 2: web application with a backend",
      "publicClient": false,
      "clientAuthenticatorType": "client-secret",
      "secret": "lab-only-backoffice-secret",
      "standardFlowEnabled": true,
      "directAccessGrantsEnabled": false,
      "implicitFlowEnabled": false,
      "fullScopeAllowed": false,
      "redirectUris": ["http://localhost:4180/oauth2/callback"],
      "webOrigins": [],
      "attributes": {
        "pkce.code.challenge.method": "S256",
        "post.logout.redirect.uris": "http://localhost:4180/"
      },
      "protocolMappers": [
        { "name": "nonce-in-refreshed-id-token", "protocol": "openid-connect",
          "protocolMapper": "oidc-nonce-backwards-compatible-mapper", "config": {} }
      ],
      "defaultClientScopes": ["basic", "acr", "roles", "profile", "email", "shipments"],
      "optionalClientScopes": ["invoices"]
    },
    {
      "clientId": "shipment-api",
      "description": "Scenario 3 and 5: API that also calls the billing API",
      "publicClient": false,
      "clientAuthenticatorType": "client-secret",
      "secret": "lab-only-shipment-api-secret",
      "standardFlowEnabled": false,
      "directAccessGrantsEnabled": false,
      "implicitFlowEnabled": false,
      "serviceAccountsEnabled": false,
      "fullScopeAllowed": false,
      "attributes": { "standard.token.exchange.enabled": "true" },
      "defaultClientScopes": ["basic", "acr", "roles"],
      "optionalClientScopes": ["invoices"]
    },
    {
      "clientId": "billing-api",
      "description": "Scenario 4, 5 and 7: downstream API",
      "publicClient": false,
      "clientAuthenticatorType": "client-secret",
      "secret": "lab-only-billing-api-secret",
      "standardFlowEnabled": false,
      "directAccessGrantsEnabled": false,
      "implicitFlowEnabled": false,
      "serviceAccountsEnabled": false,
      "fullScopeAllowed": false,
      "defaultClientScopes": ["basic", "roles"],
      "optionalClientScopes": []
    },
    {
      "clientId": "invoice-worker",
      "description": "Scenario 4: service that has no user",
      "publicClient": false,
      "clientAuthenticatorType": "client-jwt",
      "standardFlowEnabled": false,
      "directAccessGrantsEnabled": false,
      "implicitFlowEnabled": false,
      "serviceAccountsEnabled": true,
      "fullScopeAllowed": false,
      "attributes": {
        "token.endpoint.auth.signing.alg": "RS256",
        "use.jwks.string": "true"
      },
      "defaultClientScopes": ["basic", "roles", "invoices"],
      "optionalClientScopes": []
    },
    {
      "clientId": "ops-cli",
      "description": "Scenario 6: command-line tool",
      "publicClient": true,
      "standardFlowEnabled": false,
      "directAccessGrantsEnabled": false,
      "implicitFlowEnabled": false,
      "fullScopeAllowed": false,
      "attributes": {
        "oauth2.device.authorization.grant.enabled": "true",
        "pkce.code.challenge.method": "S256"
      },
      "defaultClientScopes": ["basic", "acr", "roles", "profile", "shipments"],
      "optionalClientScopes": []
    },
    {
      "clientId": "realm-automation",
      "description": "Administration as code: user lifecycle job",
      "publicClient": false,
      "clientAuthenticatorType": "client-secret",
      "secret": "lab-only-automation-secret",
      "standardFlowEnabled": false,
      "directAccessGrantsEnabled": false,
      "implicitFlowEnabled": false,
      "serviceAccountsEnabled": true,
      "fullScopeAllowed": false,
      "defaultClientScopes": ["basic", "roles"],
      "optionalClientScopes": ["kc-admin-api"]
    }
  ],
  "users": [
    {
      "id": "11111111-1111-4111-8111-111111111111", "username": "anna", "enabled": true, "email": "anna@acme.example", "emailVerified": true,
      "firstName": "Anna", "lastName": "Dispatcher",
      "credentials": [{ "type": "password", "value": "Lab-Passw0rd-anna", "temporary": false }],
      "clientRoles": { "shipment-api": ["shipment-dispatcher"], "billing-api": ["invoice-reader"] }
    },
    {
      "id": "22222222-2222-4222-8222-222222222222", "username": "viktor", "enabled": true, "email": "viktor@acme.example", "emailVerified": true,
      "firstName": "Viktor", "lastName": "Viewer",
      "credentials": [{ "type": "password", "value": "Lab-Passw0rd-viktor", "temporary": false }],
      "clientRoles": { "shipment-api": ["shipment-viewer"] }
    },
    {
      "id": "33333333-3333-4333-8333-333333333333", "username": "omar", "enabled": true, "email": "omar@acme.example", "emailVerified": true,
      "firstName": "Omar", "lastName": "Approver",
      "credentials": [
        { "type": "password", "value": "Lab-Passw0rd-omar", "temporary": false },
        { "type": "otp", "userLabel": "lab phone",
          "secretData": "{\"value\":\"LabTotpSecret0000001\"}",
          "credentialData": "{\"subType\":\"totp\",\"digits\":6,\"counter\":0,\"period\":30,\"algorithm\":\"HmacSHA1\"}" }
      ],
      "clientRoles": { "billing-api": ["invoice-approver"], "shipment-api": ["shipment-viewer"] }
    },
    {
      "username": "service-account-invoice-worker", "enabled": true,
      "serviceAccountClientId": "invoice-worker",
      "clientRoles": { "billing-api": ["invoice-reader"] }
    },
    {
      "username": "service-account-realm-automation", "enabled": true,
      "serviceAccountClientId": "realm-automation",
      "clientRoles": { "realm-management": ["view-users", "query-users", "manage-users"] }
    }
  ],
  "browserFlow": "browser-step-up",
  "authenticationFlows": [
    {
      "alias": "browser-step-up",
      "description": "Password is level 1, OTP is level 2",
      "providerId": "basic-flow", "topLevel": true, "builtIn": false,
      "authenticationExecutions": [
        { "authenticator": "auth-cookie", "authenticatorFlow": false, "requirement": "ALTERNATIVE", "priority": 10 },
        { "authenticator": "identity-provider-redirector", "authenticatorFlow": false, "requirement": "ALTERNATIVE", "priority": 20 },
        { "flowAlias": "step-up-levels", "authenticatorFlow": true, "requirement": "ALTERNATIVE", "priority": 30 }
      ]
    },
    {
      "alias": "step-up-levels", "description": "All levels",
      "providerId": "basic-flow", "topLevel": false, "builtIn": false,
      "authenticationExecutions": [
        { "flowAlias": "step-up-level-1", "authenticatorFlow": true, "requirement": "CONDITIONAL", "priority": 10 },
        { "flowAlias": "step-up-level-2", "authenticatorFlow": true, "requirement": "CONDITIONAL", "priority": 20 }
      ]
    },
    {
      "alias": "step-up-level-1", "description": "Password",
      "providerId": "basic-flow", "topLevel": false, "builtIn": false,
      "authenticationExecutions": [
        { "authenticator": "conditional-level-of-authentication", "authenticatorConfig": "level-1", "authenticatorFlow": false, "requirement": "REQUIRED", "priority": 10 },
        { "authenticator": "auth-username-password-form", "authenticatorFlow": false, "requirement": "REQUIRED", "priority": 20 }
      ]
    },
    {
      "alias": "step-up-level-2", "description": "OTP",
      "providerId": "basic-flow", "topLevel": false, "builtIn": false,
      "authenticationExecutions": [
        { "authenticator": "conditional-level-of-authentication", "authenticatorConfig": "level-2", "authenticatorFlow": false, "requirement": "REQUIRED", "priority": 10 },
        { "authenticator": "conditional-user-configured", "authenticatorFlow": false, "requirement": "REQUIRED", "priority": 15 },
        { "authenticator": "auth-otp-form", "authenticatorFlow": false, "requirement": "REQUIRED", "priority": 20 }
      ]
    }
  ],
  "authenticatorConfig": [
    { "alias": "level-1", "config": { "loa-condition-level": "1", "loa-max-age": "36000" } },
    { "alias": "level-2", "config": { "loa-condition-level": "2", "loa-max-age": "300" } }
  ],
  "identityProviders": [
    {
      "alias": "partner",
      "displayName": "Partner Carrier login",
      "providerId": "oidc",
      "enabled": true,
      "trustEmail": false,
      "firstBrokerLoginFlowAlias": "first broker login",
      "config": {
        "issuer": "https://localhost:18443/realms/partner",
        "authorizationUrl": "https://localhost:18443/realms/partner/protocol/openid-connect/auth",
        "tokenUrl": "http://localhost:8080/realms/partner/protocol/openid-connect/token",
        "jwksUrl": "http://localhost:8080/realms/partner/protocol/openid-connect/certs",
        "logoutUrl": "https://localhost:18443/realms/partner/protocol/openid-connect/logout",
        "useJwksUrl": "true",
        "validateSignature": "true",
        "clientId": "acme-logistics",
        "clientSecret": "lab-only-broker-secret",
        "clientAuthMethod": "client_secret_basic",
        "defaultScope": "openid profile email",
        "pkceEnabled": "true",
        "pkceMethod": "S256",
        "syncMode": "FORCE"
      }
    }
  ],
  "identityProviderMappers": [
    {
      "name": "carrier-agents-to-shipment-viewer",
      "identityProviderAlias": "partner",
      "identityProviderMapper": "oidc-role-idp-mapper",
      "config": {
        "syncMode": "FORCE",
        "claim": "groups",
        "claim.value": "carrier-agents",
        "role": "shipment-api.shipment-viewer"
      }
    }
  ]
}
```
