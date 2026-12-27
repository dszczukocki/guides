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
