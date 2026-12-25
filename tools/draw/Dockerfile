# Only for `make levels`: Blender as a Python package.
FROM python:3.13-slim-bookworm
RUN apt-get update \
    && apt-get install -y --no-install-recommends libegl1 libgl1 libgomp1 libice6 libsm6 libx11-6 libxext6 libxfixes3 libxi6 libxkbcommon0 libxrender1 libxxf86vm1 \
    && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir bpy==5.3.1 numpy==2.5.3 scipy==1.18.1 pillow==13.0.0
ENV HOME=/tmp
WORKDIR /work
