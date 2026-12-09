# Deploy ChartDB with Docker

This app is a static Vite build served by nginx. There is no database to migrate. Diagrams live in the browser's IndexedDB, so rebuilding the container does not wipe existing charts.

After you pull or make code changes, rebuild the image and replace the running container.

## Rebuild and restart

From the repo root in PowerShell:

```powershell
docker build -t chartdb .
```

Find the current container if you are not sure of the name:

```powershell
docker ps
```

Stop and remove it, then start a new one on port 8080:

```powershell
docker stop chartdb
docker rm chartdb
docker run -d --name chartdb -p 8080:80 chartdb
```

If the container has a different name, use that name (or the container ID from `docker ps`) in `docker stop` / `docker rm`.

If nothing is running yet, skip stop/remove and only run:

```powershell
docker run -d --name chartdb -p 8080:80 chartdb
```

Open [http://localhost:8080](http://localhost:8080).

## Optional environment flags

AI export (only if you use it):

```powershell
docker run -d --name chartdb -p 8080:80 -e OPENAI_API_KEY=<YOUR_OPEN_AI_KEY> chartdb
```

Disable analytics:

```powershell
docker run -d --name chartdb -p 8080:80 -e DISABLE_ANALYTICS=true chartdb
```

Custom inference server (do not mix with `OPENAI_API_KEY`):

```powershell
docker build `
  --build-arg VITE_OPENAI_API_ENDPOINT=<YOUR_ENDPOINT> `
  --build-arg VITE_LLM_MODEL_NAME=<YOUR_MODEL_NAME> `
  -t chartdb .

docker run -d --name chartdb `
  -e OPENAI_API_ENDPOINT=<YOUR_ENDPOINT> `
  -e LLM_MODEL_NAME=<YOUR_MODEL_NAME> `
  -p 8080:80 chartdb
```

## What the image does

The [Dockerfile](Dockerfile) builds the frontend, then serves `dist/` with nginx on port 80 inside the container. Mapping `-p 8080:80` is what makes it available at `http://localhost:8080`.
