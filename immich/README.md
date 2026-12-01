# immich

Self-hosted photo and video backup with [Immich](https://immich.app), a Google Photos replacement with phone apps that back up your camera roll automatically. Photos are stored in a local folder on the host, and a nightly job sends an encrypted copy to S3 with [restic](https://restic.net).

Runs on any host with Docker: Linux (Docker Engine) or macOS (Docker Desktop). `compose.yml` is the official Immich release compose file (v3), unchanged apart from removing the header comment. Containers use `restart: always` so the server is up whenever Docker is and your phone can back up.

## Layout

| Path | What it is | In git? |
|---|---|---|
| `.env` | Settings: storage paths, version, database password | No |
| `library/` | Your photos, videos and Immich's database dumps | No |
| `postgres/` | Live database files | No |
| `backup/backup.sh` | Nightly backup script | Yes |
| `backup/schedule.sh` | Installs the nightly job (launchd on macOS, systemd timer on Linux) | Yes |
| `backup/restore-test.sh` | Restore drill: restores and verifies the latest backup | Yes |
| `backup/backup.env` | Backup destination and credentials | No |
| `backup/restic-password` | Backup encryption password | No |

`library/` sits inside this repo but is gitignored. Never run `git clean -x` here, as it would delete your photos. To keep the photos elsewhere, set `UPLOAD_LOCATION` in `.env` to an absolute path before the first start.

## Requirements

| Tool | macOS | Debian / Ubuntu |
|---|---|---|
| Docker with Compose v2 | [Docker Desktop](https://docs.docker.com/desktop/) | [Docker Engine](https://docs.docker.com/engine/install/), then add your user to the `docker` group |
| restic ≥ 0.17 | `brew install restic` | `sudo apt install restic`, then `sudo restic self-update` if the packaged version is older |
| immich-go (Google Photos import only) | `brew install immich-go` | Binary from [releases](https://github.com/simulot/immich-go/releases) |
| AWS CLI and Terraform (one-time backup setup) | `brew install awscli terraform` | [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html), [Terraform](https://developer.hashicorp.com/terraform/install) |

## 1. Start Immich

```bash
cp .env.example .env
sed -i.bak "s/^DB_PASSWORD=.*/DB_PASSWORD=$(openssl rand -hex 24)/" .env && rm .env.bak
docker compose up -d
```

Open http://localhost:2283, click **Getting Started** and create the admin account. The first account becomes the admin. Don't click **Restore From Backup** on a fresh install: it puts the server into maintenance mode. If that happens, run `docker exec immich_server immich-admin disable-maintenance-mode`.

## 2. Connect your phone

Install the Immich app (App Store or Play Store) and enter the server URL, then turn on backup in the app and pick the albums to back up.

- Same network: `http://<host-LAN-IP>:2283` (macOS: `ipconfig getifaddr en0`, Linux: `hostname -I`).
- Anywhere: install [Tailscale](https://tailscale.com) on the host and the phone and use the host's Tailscale address. This keeps Immich off the public internet.

Phone backup only works while the host is on and Immich is running.

## 3. Import from Google Photos

1. At [takeout.google.com](https://takeout.google.com), deselect all, select only Google Photos, and export as 50GB `.zip` files. Google emails you when the export is ready.
2. Download the zips into one folder. Don't unzip them.
3. In Immich, go to your avatar > Account Settings > API Keys and create a key.
4. Import with [immich-go](https://github.com/simulot/immich-go), which reads the zips directly and restores dates, locations and albums from Takeout's `.json` files:

```bash
immich-go upload from-google-photos --server=http://localhost:2283 --api-key=YOUR_KEY --dry-run ~/Downloads/takeout-*.zip
```

Drop `--dry-run` once the summary looks right. With `--on-errors=continue` a single bad file doesn't stop a long import. Checked against immich-go 0.32; see `immich-go upload from-google-photos --help` for the current flags.

Photos are stored once, so the library needs as much free disk as your Google Photos usage (shown at [one.google.com/storage](https://one.google.com/storage)), plus about 10% for thumbnails. During the import you also need room for the Takeout zips, which you can delete once Immich shows everything.

## 4. Nightly cloud backup

Every night at 03:00, `backup/backup.sh` dumps the database into the library and uploads `library/` with restic to the `immich/` folder of the shared S3 backups bucket. Files are encrypted on the host before upload and only changes are sent. The bucket and the `immich-backup` IAM user are managed in [../terraform](../terraform).

One-time setup:

```bash
cd ../terraform && terraform apply                       # bucket + IAM user
aws iam create-access-key --user-name immich-backup --profile personal
cd ../immich/backup
cp backup.env.example backup.env && chmod 600 backup.env # fill in the repository URL and key
(umask 077 && openssl rand -base64 32 > restic-password)  # save it in your password manager too
./backup.sh init
./backup.sh
./restore-test.sh
./schedule.sh install 03:00
```

On Linux the job is a systemd user timer, which only runs while you're logged in unless you enable lingering once: `sudo loginctl enable-linger $USER`. To get failure alerts on your phone, set `NTFY_URL` in `backup.env`.

Day-to-day checks, restores, disaster recovery and troubleshooting are in the [Immich backup runbook](../docs/runbooks/immich-backup.md).

## Updating

```bash
docker compose pull && docker compose up -d
```

`IMMICH_VERSION=v3` follows v3.x releases. Read the [release notes](https://github.com/immich-app/immich/releases) before a major version jump, and replace `compose.yml` with that release's `docker-compose.yml`.
