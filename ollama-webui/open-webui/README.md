# Open WebUI

Runs [Open WebUI](https://github.com/open-webui/open-webui), a ChatGPT-style UI, in Docker.

Defined in the root [`compose.yml`](../compose.yml) alongside Ollama — run compose commands from
the repo root, not this folder.

## Start / stop

```bash
docker compose up -d      # creates + starts both containers
docker compose stop open-webui
docker compose start open-webui
docker compose down       # remove containers (volumes with your data are kept)
```

## Access

Open http://localhost:3000 and create an admin account on first visit (local only, not synced anywhere).

## Connecting to Ollama

Both services share the compose network, so Open WebUI reaches Ollama at `http://ollama:11434`
(set via `OLLAMA_BASE_URL` in `compose.yml`) — models you pull with `ollama pull` show up in the
model picker automatically, no extra config needed.
