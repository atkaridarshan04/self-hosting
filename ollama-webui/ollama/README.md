# Ollama

Runs [Ollama](https://ollama.com) in Docker, serving its API on `11434`.

Defined in the root [`compose.yml`](../compose.yml) alongside Open WebUI — run compose commands
from the repo root, not this folder.

## Start / stop

```bash
docker compose up -d      # creates + starts both containers
docker compose stop ollama
docker compose start ollama
docker compose down       # remove containers (volumes with your models are kept)
```

## Pull and run a model

```bash
docker exec -it ollama ollama pull llama3.2
docker exec -it ollama ollama run llama3.2
```

## Useful commands

```bash
docker exec -it ollama ollama list          # models you've pulled
docker exec -it ollama ollama rm llama3.2    # delete a model
docker exec -it ollama ollama ps             # currently loaded models
```

## API

```bash
curl http://localhost:11434/api/generate -d '{
  "model": "llama3.2",
  "prompt": "Why is the sky blue?"
}'
```

Models are stored in the `ollama` named volume, so they survive `down`/`up`.
