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
