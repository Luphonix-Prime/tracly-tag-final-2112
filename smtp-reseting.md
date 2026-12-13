### Why SMTP is failing in the VPS Docker image
Your backend container **is** reaching `smtp.gmail.com:587` (`user=ariontra.team@gmail.com`), and Google's server rejected the password with:
`535-5.7.8 Username and Password not accepted (EAUTH)`

That means the `SMTP_PASS` currently in `tracelytag-secrets` (`passLen: 19`) is **not** a valid App Password for `ariontra.team@gmail.com` (either a normal Gmail password was entered, or the App Password was created under a different Google account in your browser).

---

### Fix SMTP & Trigger the Supermaster Setup Emails Now

1. **Generate a fresh App Password specifically for `ariontra.team@gmail.com`**:
   - Open an incognito window, sign in **only** to `ariontra.team@gmail.com`, make sure **2-Step Verification** is ON, and go to `https://myaccount.google.com/apppasswords`.
   - Create a new App Password and copy the 16 letters (remove spaces).

2. **Update the Kubernetes Secret & restart backend** (replace `16CHARAPPPASSWORD`):
```bash
sudo kubectl patch secret tracelytag-secrets -n tracelytag --type merge \
  -p '{"stringData":{"SMTP_USER":"ariontra.team@gmail.com","SMTP_PASS":"16CHARAPPPASSWORD"}}'

sudo kubectl rollout restart deployment/tracelytag-backend -n tracelytag
sudo kubectl rollout status deployment/tracelytag-backend -n tracelytag
```

3. **Verify SMTP succeeds (`250 2.0.0 OK`)**:
```bash
sudo kubectl exec -it -n tracelytag deployment/tracelytag-backend -- node -e '
const nodemailer = require("/app/artifacts/api-server/node_modules/nodemailer");
const t = nodemailer.createTransport({
  host: process.env.SMTP_HOST,
  port: parseInt(process.env.SMTP_PORT || "587", 10),
  secure: process.env.SMTP_SECURE === "true",
  auth: { user: process.env.SMTP_USER, pass: (process.env.SMTP_PASS || "").replace(/\s+/g, "") }
});
t.verify().then(() => console.log("SMTP AUTH OK!")).catch(e => { console.error("FAILED:", e.message); process.exit(1); });
'
```

4. **Trigger the Supermaster setup emails immediately** (clears any stale unused tokens and runs `seed.mjs` directly):
```bash
sudo kubectl exec -i -n tracelytag deployment/tracelytag-postgres -- psql -U tracelytag -d tracelytag -c \
  "DELETE FROM password_resets WHERE used = false AND user_id IN (SELECT id FROM users WHERE role = 'super_master');"

sudo kubectl exec -it -n tracelytag deployment/tracelytag-backend -- node ./artifacts/api-server/dist/seed.mjs
```

*(Make sure you have pushed our latest `bootstrap.ts` + `seed.ts` commits and run a Jenkins build first so `seed.mjs` inside the pod has `ensureSupermasterAccounts`.)*