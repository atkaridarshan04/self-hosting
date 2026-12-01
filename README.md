# self-hosting

Docker Compose setups for self-hosted services, one folder per stack.

## Stacks

- [ollama-webui](ollama-webui) — Ollama + Open WebUI for running LLMs locally
- [immich](immich) — Immich photo and video backup, with a nightly encrypted restic backup to S3

Shared AWS resources (the backups bucket and per-stack IAM users) live in [terraform](terraform).

Operational docs live in [docs](docs):

- [Immich backup runbook](docs/runbooks/immich-backup.md) — checks, restores, disaster recovery

To add another stack, drop a new folder in with its own `compose.yml` and README.
