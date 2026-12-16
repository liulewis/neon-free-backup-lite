# Neon Backup — Free Lite Version

> Live-tested 2026-11-14 on a free Neon project: backup and branch restore both passed.

Neon's free tier point-in-time recovery (PITR) only covers **6 hours**. If you discover a data loss more than 6 hours after it happened, PITR cannot help you. This lite version gives you a weekly off-site backup, free, in about 10 minutes of setup.

## What it does

- Every Sunday, dumps your Neon database with `pg_dump` (custom format) and uploads it to your own Cloudflare R2 bucket.
- Deletes its own backups older than 28 days.
- Uses the **direct** Neon host (not the pooler), pins the PostgreSQL 18 client, and excludes the `neon_auth` schema — the three details that most commonly break a hand-rolled Neon backup.

## What it does NOT do (full kit, $29 early-bird presale)

- **No encryption** — the dump is uploaded unencrypted. The R2 bucket is private, but anyone with your R2 credentials can read it.
- **No restore drill** — nothing here proves a restore works. The full kit includes a drill script that restores into a fresh branch and verifies row counts.
- **No watchdog** — GitHub silently disables scheduled workflows in **public** repos after 60 days without activity. The full kit watches for that and alerts you.
- **No egress calculator, no full preflight validator.**

## Setup (10 minutes)

1. **Use a private repo.** GitHub disables scheduled workflows in public repos after 60 days without activity — silently.
2. Create an R2 bucket + API token (Object Read/Write on that bucket).
3. Copy the **direct** connection string from Neon Dashboard → Connection Details. It looks like:

   ```
   postgresql://user:pass@ep-xxx.us-east-2.aws.neon.tech/neondb?sslmode=require&channel_binding=require
   ```

   The host must **not** contain `-pooler`. The pooler host runs PgBouncer in transaction mode and cannot run `pg_dump` — the error message will never tell you that.
4. Add repo secrets: `NEON_DB_URL`, `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET`.
5. Copy this folder's files to your repo root (workflows in a subfolder do **not** run on their own).
6. Actions → Neon Backup (Lite) → Run workflow. Check R2.

## Egress warning

Neon's free tier allows **5 GB/month of egress per project, counted on uncompressed bytes**. A 500 MB database dumped weekly is ~2 GB/month (fine); dumped daily it is ~15 GB/month (over the cap). Keep it weekly.

## Scope

Database only. `neon_auth` is excluded on purpose (it belongs to Neon's managed auth; restoring it into a new project or branch fails). If you use Neon Auth, back up your auth users separately.

## Want the full kit?

The full Neon Postgres Backup Kit (presale, $29 early-bird) adds GPG encryption, a restore drill with a runbook, a watchdog that alerts you if the backup stops running, and an egress calculator — [presale page](https://franklinlewis711.gumroad.com/l/haclek).

## License

MIT. See [LICENSE](LICENSE).
