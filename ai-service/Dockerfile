FROM python:3.11-slim

# OpenCV needs these two system libraries.
RUN apt-get update && apt-get install -y --no-install-recommends libgl1 libglib2.0-0 && rm -rf /var/lib/apt/lists/*

RUN useradd --create-home app
WORKDIR /app

# A newer pip continues a download after a lost connection. The cache keeps what was downloaded.
ENV PIP_RESUME_RETRIES=20 PIP_TIMEOUT=60
RUN --mount=type=cache,target=/root/.cache/pip pip install --upgrade pip
# The CPU build of torch is much smaller than the default one.
RUN --mount=type=cache,target=/root/.cache/pip pip install torch==2.15.0 torchvision==0.29.2 --index-url https://download.pytorch.org/whl/cpu
COPY requirements.txt .
RUN --mount=type=cache,target=/root/.cache/pip pip install -r requirements.txt

USER app
ENV YOLO_CONFIG_DIR=/tmp
# Download the CLIP model now, so the service starts without internet.
RUN python -c "import open_clip; open_clip.create_model_and_transforms('ViT-B-32', pretrained='openai')"

COPY . .
EXPOSE 8000
CMD ["uvicorn", "api.main:app", "--host", "0.0.0.0", "--port", "8000"]
