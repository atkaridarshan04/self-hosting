# Immich backup runbook

## How it works

| What | Where |
|---|---|
| Live photos, videos, Immich's own DB dumps | `immich/library/` on the host |
| Backup destination | `s3://<backups bucket>/immich/`, restic repository, STANDARD_IA, us-east-2 |
| Access | IAM user `immich-backup` (`terraform/main.tf`), limited to the `immich/` folder |
| Schedule | 03:00 nightly via `schedule.sh`: launchd job `local.immich.backup` on macOS, systemd user timer `immich-backup.timer` on Linux. Missed runs happen when the host is back. |
| Retention | 7 daily, 4 weekly, 12 monthly snapshots; 5% of the data is re-read and verified every Sunday |
| Protection | Bucket Object Lock, COMPLIANCE, 1 year: nothing written can be deleted for a year, not even by the AWS root user |
| Secrets | `backup.env` (key) and `restic-password`, both gitignored. **The restic password must also be in your password manager.** |
| Alerts | On failure: ntfy push if `NTFY_URL` is set in `backup.env`, a desktop notification where one is available, and always `logs/backup.log` |

All commands below run from `immich/backup/`.

Each run: `pg_dump` into `library/database-backup/immich-database.sql`, then `restic backup library/` (skipping `thumbs/` and `encoded-video/`), then `restic forget --prune`. Immich also writes its own compressed DB dumps to `library/backups/` at 02:00, and those are included too.

## Daily checks

```bash
tail -20 logs/backup.log
./backup.sh restic snapshots
./schedule.sh status
```

A failed run sends an alert (see above). A run "with warnings" (for example Immich was stopped, so no fresh DB dump) still uploads the files.

## Run a backup now

```bash
./backup.sh
```

## Verification log

| Date | What | Result |
|---|---|---|
| 2026-12-01 | First backup, snapshot `705f6f5a` | 1,405 files, 5.65 GiB in 15 min (~6 MB/s upload) |
| 2026-12-01 | `restore-test.sh` from S3 | Passed: 5.65 GiB restored in 7.5 min; all 1,405 files identical to the live library; DB dump loaded with 614 photos, 86 videos, 3 albums, matching live |
| 2026-12-01 | Scheduled run on macOS (`launchctl kickstart`) | Passed: incremental snapshot `29c63394`, 1 MiB stored, 7 s |
| 2026-12-01 | Key scope | `immich-backup` key can list and write `immich/`; listing the bucket root and other folders is denied |

Add a row after each restore drill.

## Restore drill (monthly)

```bash
./restore-test.sh
```

Restores the latest snapshot to a temp folder, checks every file against the live library byte for byte, and loads the DB dump into a throwaway Postgres to compare photo, video and album counts. Needs free disk about the size of the library and a stable connection: if the network drops mid-download, restic can sit idle for minutes, so stop it (`pkill -f 'restic restore'`) and run it again. The temp folder is removed either way.

## Restore a few photos

```bash
./backup.sh restic find 'IMG_1234*'
./backup.sh restic restore latest --target ~/immich-restore --include '/path/from/find/output'
```

Or browse a snapshot like a folder (needs FUSE: macFUSE on macOS, `fuse3` on Linux):

```bash
mkdir -p ~/immich-mount && ./backup.sh restic mount ~/immich-mount
```

## Full disaster recovery (new host)

Works on any macOS or Linux host with Docker.

1. Install the requirements from the [Immich README](../../immich/README.md#requirements): Docker, restic, and the AWS CLI if a new access key is needed.
2. Clone this repo. In `immich/`, recreate `.env` from `.env.example` (any new `DB_PASSWORD`).
3. In `immich/backup/`, create `backup.env` from the example and `restic-password` from your password manager. If the old access key is gone, create a new one: `aws iam create-access-key --user-name immich-backup --profile personal`.
4. Restore the files:

   ```bash
   ./backup.sh restic restore latest --target ~/immich-restore
   mv ~/immich-restore/<old full path>/immich/library ../library
   ```

5. `docker compose up -d` in `immich/`, open http://localhost:2283 and choose **Restore From Backup**. Pick the newest dump from `backups/`, or upload `database-backup/immich-database.sql` after `gzip`ing it. Immich restarts with all albums, people and metadata.
6. Reinstall the schedule: `./schedule.sh install 03:00` (on Linux also `sudo loginctl enable-linger $USER`).

## Rotate the access key

```bash
aws iam create-access-key --user-name immich-backup --profile personal
# put the new key in backup.env, run ./backup.sh to confirm, then:
aws iam delete-access-key --user-name immich-backup --access-key-id OLD_KEY_ID --profile personal
```

## Troubleshooting

| Symptom | Fix |
|---|---|
| Scheduled run didn't happen | `./schedule.sh status`. Linux: check `journalctl --user -u immich-backup` and that lingering is on. macOS: check `logs/launchd.log`. |
| `permission denied` on `docker exec` (Linux) | Add your user to the `docker` group, then log in again. |
| `repository is already locked` | A run was killed. Check no backup is running, then `./backup.sh restic unlock`. |
| `another backup is already running` but none is | Remove the stale lock folder: `rmdir .lock` |
| `AccessDenied` | Key deleted or rotated, or `RESTIC_REPOSITORY` points outside `immich/`. |
| `database dump skipped` | Immich wasn't running. Start it; the next run dumps again. |
| Wrong password | Use the one from the password manager. Without it the backup cannot be decrypted. |

## Costs and Object Lock

Everything restic uploads stays (and is billed) for at least a year, even after `forget --prune` removes it from the repository: deletes only add delete markers. Old versions are kept after their lock ends too, until a lifecycle rule is added in `terraform/`. For a photo library that mostly grows, the extra cost is small. At STANDARD_IA prices, 6GB is roughly $0.08 a month (check current AWS pricing).
