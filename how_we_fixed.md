lets first check tables in db

Run this command on your VPS terminal to list all tables in the tracelytag database:

bash
sudo kubectl exec -it -n tracelytag deployment/tracelytag-postgres -- psql -U tracelytag -d tracelytag -c "\dt"

(Or to inspect all schemas: SELECT table_schema, table_name FROM information_schema.tables WHERE table_schema NOT IN ('pg_catalog', 'information_schema');)

Please share what it returns.

ubuntu@vps-c41052f2:~$ sudo kubectl exec -it -n tracelytag deployment/tracelytag-postgres -- psql -U tracelytag -d tracelytag -c "\dt"                                                                                                          Did not find any relations.   

The database is empty because the table definitions have not been created in PostgreSQL yet.

Run this single command block on your VPS terminal. It will create all the tables, populate the default users, and verify them:

bash
# 1. Create all tables in the tracelytag database
sudo kubectl exec -i -n tracelytag deployment/tracelytag-postgres -- psql -U tracelytag -d tracelytag << 'EOF'
CREATE TABLE IF NOT EXISTS "companies" (
	"id" serial PRIMARY KEY NOT NULL,
	"name" text NOT NULL,
	"email" text NOT NULL,
	"address" text NOT NULL,
	"gstin" text,
	"subscription_plan" text NOT NULL DEFAULT 'enterprise',
	"subscription_status" text NOT NULL DEFAULT 'active',
	"subscription_expires_at" text,
	"razorpay_order_id" text,
	"razorpay_payment_id" text,
	"company_url" text,
	"api_key" text,
	"pan" text,
	"cin" text,
	"msme_registration_no" text,
	"fssai_license_no" text,
	"drug_license_no" text,
	"iec_code" text,
	"company_prefix" text,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
CREATE TABLE IF NOT EXISTS "users" (
	"id" serial PRIMARY KEY NOT NULL,
	"username" text NOT NULL UNIQUE,
	"email" text NOT NULL,
	"phone" text,
	"password_hash" text NOT NULL,
	"role" text NOT NULL,
	"company_id" integer REFERENCES "companies"("id") ON DELETE SET NULL,
	"is_active" boolean DEFAULT true NOT NULL,
	"enabled_modules" text DEFAULT 'dashboard,companies,users,products,locations,batches,generate_codes,mapping_code,customer_scan,summary,reports' NOT NULL,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
CREATE TABLE IF NOT EXISTS "products" (
	"id" serial PRIMARY KEY NOT NULL,
	"company_id" integer REFERENCES "companies"("id") ON DELETE CASCADE,
	"sku_id" text NOT NULL,
	"name" text NOT NULL,
	"sku_size" text NOT NULL,
	"marketed_by" text NOT NULL,
	"sap_description" text,
	"gtin" text,
	"mrp" double precision NOT NULL,
	"registration_no" text,
	"hsn_code" text,
	"gst_rate" double precision,
	"unit" text,
	"weight_value" double precision,
	"weight_unit" text,
	"packaging_type" text,
	"shelf_life_days" integer,
	"country_of_origin" text,
	"is_gs1_compliant" boolean DEFAULT false,
	"l1_size" integer NOT NULL,
	"l2_size" integer NOT NULL,
	"shipper_size" integer NOT NULL,
	"caution_logo_url" text,
	"product_logo_url" text,
	"label_pdf_url" text,
	"expiry_date" text NOT NULL,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
CREATE TABLE IF NOT EXISTS "locations" (
	"id" serial PRIMARY KEY NOT NULL,
	"company_id" integer REFERENCES "companies"("id") ON DELETE CASCADE,
	"location_type" text NOT NULL,
	"unique_name" text NOT NULL,
	"location_name" text NOT NULL,
	"contact_no" text NOT NULL,
	"state" text NOT NULL,
	"city" text NOT NULL,
	"address" text NOT NULL,
	"gln" text,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
CREATE TABLE IF NOT EXISTS "batches" (
	"id" serial PRIMARY KEY NOT NULL,
	"product_id" integer NOT NULL REFERENCES "products"("id") ON DELETE CASCADE,
	"batch_number" text NOT NULL,
	"mfg_date" text NOT NULL,
	"expiry_date" text NOT NULL,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text,
	CONSTRAINT "batches_product_id_batch_number_unique" UNIQUE("product_id","batch_number")
);
CREATE TABLE IF NOT EXISTS "codes" (
	"id" serial PRIMARY KEY NOT NULL,
	"product_id" integer NOT NULL REFERENCES "products"("id") ON DELETE CASCADE,
	"batch_id" integer REFERENCES "batches"("id") ON DELETE CASCADE,
	"level" text NOT NULL,
	"raw_string" text NOT NULL UNIQUE,
	"serial_number" text,
	"sscc_code" text,
	"mapped" boolean DEFAULT false NOT NULL,
	"mapped_at" text,
	"mapped_by_user_id" integer REFERENCES "users"("id") ON DELETE SET NULL,
	"location_id" integer REFERENCES "locations"("id") ON DELETE SET NULL,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
CREATE TABLE IF NOT EXISTS "passkeys" (
	"id" serial PRIMARY KEY NOT NULL,
	"user_id" integer NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
	"credential_id" text NOT NULL UNIQUE,
	"public_key" text NOT NULL,
	"counter" integer DEFAULT 0 NOT NULL,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
CREATE TABLE IF NOT EXISTS "device_codes" (
	"id" serial PRIMARY KEY NOT NULL,
	"device_code" text NOT NULL UNIQUE,
	"user_code" text NOT NULL UNIQUE,
	"user_id" integer REFERENCES "users"("id") ON DELETE CASCADE,
	"status" text NOT NULL,
	"expires_at" text NOT NULL,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
CREATE TABLE IF NOT EXISTS "customer_scans" (
	"id" serial PRIMARY KEY NOT NULL,
	"code_id" integer NOT NULL REFERENCES "codes"("id") ON DELETE CASCADE,
	"customer_name" text NOT NULL,
	"mobile_number" text NOT NULL,
	"zip_code" text NOT NULL,
	"city" text NOT NULL,
	"scan_time" text NOT NULL,
	"scan_date" text NOT NULL,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
CREATE TABLE IF NOT EXISTS "counter" (
	"id" serial PRIMARY KEY NOT NULL,
	"code_id" integer NOT NULL REFERENCES "codes"("id") ON DELETE CASCADE,
	"raw_link" text NOT NULL,
	"scan_count" integer DEFAULT 1 NOT NULL,
	"first_scanned_at" text NOT NULL,
	"last_scanned_at" text NOT NULL
);
CREATE TABLE IF NOT EXISTS "system_configs" (
	"key" text PRIMARY KEY NOT NULL,
	"value" text NOT NULL
);
CREATE TABLE IF NOT EXISTS "sso_requests" (
	"id" serial PRIMARY KEY NOT NULL,
	"username" text NOT NULL,
	"email" text NOT NULL,
	"full_name" text,
	"phone" text,
	"provider" text DEFAULT 'SSO' NOT NULL,
	"company_name" text,
	"requested_role" text DEFAULT 'operator' NOT NULL,
	"status" text DEFAULT 'pending' NOT NULL,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
CREATE TABLE IF NOT EXISTS "marketed_by" (
	"id" serial PRIMARY KEY NOT NULL,
	"company_id" integer REFERENCES "companies"("id") ON DELETE CASCADE,
	"name" text NOT NULL,
	"email" text,
	"phone" text,
	"address" text,
	"gstin" text,
	"pan" text,
	"cin" text,
	"fssai_license_no" text,
	"drug_license_no" text,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
CREATE TABLE IF NOT EXISTS "password_resets" (
	"id" serial PRIMARY KEY NOT NULL,
	"user_id" integer NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
	"token" text NOT NULL UNIQUE,
	"otp_code" text NOT NULL,
	"expires_at" text NOT NULL,
	"used" boolean DEFAULT false NOT NULL,
	"created_at" text NOT NULL DEFAULT CURRENT_TIMESTAMP::text
);
EOF
# 2. Seed default users and sample data
sudo kubectl exec -it -n tracelytag deployment/tracelytag-backend -- node ./artifacts/api-server/dist/seed.mjs
# 3. Check that users now exist
sudo kubectl exec -it -n tracelytag deployment/tracelytag-postgres -- psql -U tracelytag -d tracelytag -c "SELECT id, username, email, role, is_active FROM users;"

Paste the output once comp


## PERmission error

Analyzed how_we_fixed.md:L1-200
Analyzed Jenkinsfile:L128-220

[how_we_fixed.md](file:///c:/Users/Keval/Documents/tracelytag/my-merger/tracly-tag-final/how_we_fixed.md) only documents the PostgreSQL table creation and seeding fix (`CREATE TABLE ...` + `seed.mjs`) — it does not cover this `k3s.yaml` permission error.

### Why this happens
In [Jenkinsfile](file:///c:/Users/Keval/Documents/tracelytag/my-merger/tracly-tag-final/Jenkinsfile#L135-L143), the pipeline checks `-f` and `-s` on `/etc/rancher/k3s/k3s.yaml` (which succeed without read access) and then tries to `cp` it as the `jenkins` user.  
By default, K3s creates `/etc/rancher/k3s/k3s.yaml` with `0600` (`root:root`) permissions and **resets it back to `0600` on every K3s restart or upgrade**, so a one-time `chmod 644` eventually breaks again.

---

### Permanent Fix on the VPS

Run this on your OVH Ubuntu VPS so K3s always writes `/etc/rancher/k3s/k3s.yaml` with `0644` permissions across restarts and reboots:

```bash
# 1. Permanently configure K3s to set 0644 on k3s.yaml
sudo mkdir -p /etc/rancher/k3s
grep -q 'write-kubeconfig-mode' /etc/rancher/k3s/config.yaml 2>/dev/null || echo 'write-kubeconfig-mode: "0644"' | sudo tee -a /etc/rancher/k3s/config.yaml

# 2. Restart K3s to apply the config immediately
sudo systemctl restart k3s

# 3. Verify permissions on host and inside the Jenkins container
ls -la /etc/rancher/k3s/k3s.yaml
docker exec jenkins test -r /etc/rancher/k3s/k3s.yaml && echo "OK: Jenkins can read k3s.yaml"
```

---

### Optional: Stricter Alternative (without `0644` on the host)
If you prefer keeping `/etc/rancher/k3s/k3s.yaml` at `0600`, copy it once into Jenkins's persistent home (`docker exec -u root jenkins sh -c 'mkdir -p /var/jenkins_home/.kube && cp /etc/rancher/k3s/k3s.yaml /var/jenkins_home/.kube/config && chown -R jenkins:jenkins /var/jenkins_home/.kube && chmod 600 /var/jenkins_home/.kube/config'`) and change `[ -f "/etc/rancher/k3s/k3s.yaml" ]` in [Jenkinsfile](file:///c:/Users/Keval/Documents/tracelytag/my-merger/tracly-tag-final/Jenkinsfile#L135) to `[ -r "/etc/rancher/k3s/k3s.yaml" ]` so it falls back to `${HOME}/.kube/config`. (Note: if K3s rotates its certs/tokens later, you would need to re-copy it.)