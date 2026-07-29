# ollama-webui

Docker Compose setup for running LLMs locally: [Ollama](ollama) (model server) +
[Open WebUI](open-webui) (chat UI on top of it).

Both containers use `restart: "no"` — after `docker compose up -d` they won't auto-start on
reboot; start them manually with `docker compose start` when you want them running.

One `compose.yml` at the root runs both, on the same Docker network, so Open WebUI reaches
Ollama at `http://ollama:11434` automatically.

## Quick start

```bash
docker compose up -d
docker exec -it ollama ollama pull llama3.2
```

Then open http://localhost:3000.

See each folder's README for details: [ollama/README.md](ollama/README.md),
[open-webui/README.md](open-webui/README.md).
