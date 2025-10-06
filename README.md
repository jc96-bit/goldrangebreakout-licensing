# GoldRangeBreakout Licensing API (Render + Supabase)

This repo is a ready-to-deploy implementation of a simple MT5 EA license check, **fail-closed**.  
EA name: **GoldRangeBreakout**  
Product SKU (example): **EA-GRB-001**

## Overview
- Buyers enter their MT5 account number after purchase.
- Your EA calls `GET /v1/check` on start and periodically.
- If the license + activation are valid → API returns `OK|...` and the EA runs.
- If you revoke the license or remove the activation → EA stops on next check.

---

## 1) Database (Supabase: Postgres)
Create a Supabase project. In the SQL editor, run:

```
\i sql/setup.sql
```

Then insert the product and (optionally) a sample license:

```
\i sql/sample_data.sql
```

**Where to find your connection string:**  
Supabase → Project Settings → Database → Connection string (PostgreSQL).

---

## 2) Render deployment
1. Push this folder to a GitHub repo.
2. On https://render.com → New → Web Service → Connect your repo.
3. Render will autodetect Python via `requirements.txt`.
4. Build command: `pip install -r requirements.txt`
5. Start command: `gunicorn app:app --bind 0.0.0.0:$PORT --workers 2`
6. **Environment variable:** `DATABASE_URL` → your Supabase Postgres connection string (SSL required; app forces it).
7. Deploy. You’ll get an HTTPS URL like `https://your-app.onrender.com`.

**Health check:** open `/healthz` to see `ok`.

---

## 3) Test the endpoint
Replace values with your real ones:

```bash
curl "https://your-app.onrender.com/v1/check?license_key=EA-GRB-001-ABCD-1234&account=12345678&sku=EA-GRB-001"
```

- Expected: `OK|expires=none` (if your sample data matches the account you activated).
- If not activated/revoked/expired: `DENIED|reason=...`

---

## 4) MT5 EA integration (fail-closed)
In MT5: **Tools → Options → Expert Advisors → Allow WebRequest for listed URL** → add your Render base URL.

Use the example file in `ea/GoldRangeBreakout_LicenseCheck.mq5` or copy its core into your EA.  
Fail-closed means: if license check fails, the EA **does not trade** (returns `INIT_FAILED` on init).

---

## 5) Revoking a license
- In Supabase → `licenses.status = 'revoked'`, or
- Remove the relevant row from `activations` for that account.

The EA will stop on next periodic check or restart.

---

## 6) Optional HWID binding (simple mode)
- When you first receive `hwid` from the EA, store it (or a hash) in `activations.hwid_hash`.
- Thereafter, the API requires an exact match (already implemented).  
  If you don’t want HWID enforcement, keep `hwid_hash` NULL.

---

## Notes
- This API returns simple text responses to keep MQL5 parsing trivial.
- The EA example checks periodically; adjust interval as you like.
- Keep your `DATABASE_URL` safe—**only set it in Render Environment**.

---

## Files
- `app.py` — Flask API
- `requirements.txt` — Python deps
- `render.yaml` — optional Render config
- `sql/setup.sql` — schema
- `sql/sample_data.sql` — product + sample license
- `ea/GoldRangeBreakout_LicenseCheck.mq5` — MQL5 snippet (fail-closed)
