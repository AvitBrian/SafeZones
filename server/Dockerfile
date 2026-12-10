# Two images from one file:
#   docker build -t safezones-server .     the daily prediction job (last stage, the default)
#   docker compose build                   the development image (target "dev"): tests,
#                                          scripts and the job, with the source mounted
FROM python:3.12-slim AS base

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    OMP_NUM_THREADS=1

WORKDIR /app

COPY requirements.txt .
RUN pip install -r requirements.txt

# Development: adds pytest and ruff. compose.yaml mounts server/ at /app, so
# results, figures, data and road features are written to your folder.
FROM base AS dev
COPY requirements-dev.txt .
RUN pip install -r requirements-dev.txt
CMD ["pytest", "-q"]

# Prediction job: reads flaggedZones, writes AI predictions, then exits.
FROM base AS job
COPY safezones_server ./safezones_server
COPY geodata ./geodata

# Run as an unprivileged user
RUN useradd --create-home --uid 10001 safezones && chown -R safezones:safezones /app
USER safezones

ENTRYPOINT ["python", "-m", "safezones_server"]
CMD ["run"]
