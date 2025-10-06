import os
from datetime import datetime, timezone
from flask import Flask, request, Response
import psycopg2
import psycopg2.extras
import socket
from urllib.parse import urlparse


app = Flask(__name__)

# Expected environment variables (set in Render dashboard):
# DATABASE_URL=postgres://USER:PASSWORD@HOST:PORT/DBNAME  (Use Supabase connection string; require SSL)
# Optional: ALLOW_ORIGIN for CORS if you later add a web dashboard calling this API from a browser

def get_conn():
    """
    Force IPv4 by resolving the Supabase hostname to an IPv4 address and passing
    both host (for TLS/SNI) and hostaddr (actual IPv4 to connect).
    """
    dsn = os.environ["DATABASE_URL"]  # e.g. postgres://user:pass@db.xxxxxx.supabase.co:5432/postgres
    parsed = urlparse(dsn)

    host = parsed.hostname
    port = parsed.port or 5432
    user = parsed.username
    password = parsed.password
    dbname = parsed.path.lstrip("/") or "postgres"

    # Resolve IPv4 only
    ipv4 = None
    for af, socktype, proto, canonname, sa in socket.getaddrinfo(host, port, socket.AF_INET):
        ipv4 = sa[0]
        break
    if not ipv4:
        raise RuntimeError("Could not resolve IPv4 address for database host")

    return psycopg2.connect(
        host=host,           # keep the hostname for TLS/SNI
        hostaddr=ipv4,       # connect via IPv4
        port=port,
        user=user,
        password=password,
        dbname=dbname,
        sslmode="require",
    )


def denied(reason: str) -> Response:
    return Response(f"DENIED|reason={reason}", mimetype="text/plain")

@app.get("/healthz")
def healthz():
    return Response("ok", mimetype="text/plain")

@app.get("/v1/check")
def check():
    # Required query params
    license_key = request.args.get("license_key", "").strip()
    account     = request.args.get("account", "").strip()
    sku         = request.args.get("sku", "").strip()  # product SKU, e.g., EA-GRB-001
    hwid        = request.args.get("hwid", "").strip() # optional machine/terminal fingerprint

    if not license_key or not account or not sku:
        return denied("missing_params")

    try:
        with get_conn() as conn:
            with conn.cursor(cursor_factory=psycopg2.extras.DictCursor) as cur:
                # 1) resolve product by SKU
                cur.execute("SELECT id FROM public.products WHERE sku = %s", (sku,))
                prod = cur.fetchone()
                if not prod:
                    return denied("unknown_product")
                product_id = prod["id"]

                # 2) fetch license for that product + key
                cur.execute(
                    """
                    SELECT id, status, expires_at
                    FROM public.licenses
                    WHERE license_key = %s AND product_id = %s
                    """,
                    (license_key, product_id),
                )
                lic = cur.fetchone()
                if not lic:
                    return denied("license_not_found")

                if lic["status"] != "active":
                    return denied("license_not_active")

                if lic["expires_at"] and lic["expires_at"] < datetime.now(timezone.utc):
                    return denied("license_expired")

                # 3) check activation for this account
                cur.execute(
                    """
                    SELECT id, hwid_hash
                    FROM public.activations
                    WHERE license_id = %s AND product_id = %s AND account_number = %s
                    """,
                    (lic["id"], product_id, account),
                )
                act = cur.fetchone()
                if not act:
                    return denied("account_not_activated")

                # Optional HWID enforcement: if activation row has a stored hash, require match
                if act["hwid_hash"]:
                    if not hwid:
                        return denied("hwid_required")
                    # constant-time compare
                    provided = hwid.strip()
                    stored = act["hwid_hash"]
                    if provided != stored:
                        return denied("hwid_mismatch")

                exp = lic["expires_at"].date().isoformat() if lic["expires_at"] else "none"
                return Response(f"OK|expires={exp}", mimetype="text/plain")

    except Exception as e:
        # Do NOT expose internal errors. Log minimal info to help debugging on Render logs.
        print("ERROR /v1/check:", repr(e))
        return denied("server_error")

if __name__ == "__main__":
    # Local dev only (Render will run via the start command)
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", "8000")), debug=False)
