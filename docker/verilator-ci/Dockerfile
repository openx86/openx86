 # CI image: prebuilt Verilator (pinned version) to avoid building it from scratch on every test run.
# Build and push: see .github/workflows/verilator-ci-image.yml
#
# g++/make are still needed at runtime: Verilator translates the design to C++ and compiles the simulator inside the image.

FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    help2man \
    perl \
    python3 \
    make \
    autoconf \
    g++ \
    flex \
    bison \
    libfl2 \
    libfl-dev \
    zlib1g \
    zlib1g-dev \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

ARG VERILATOR_REF=v5.046
RUN git clone --depth 1 --branch "${VERILATOR_REF}" \
        https://github.com/verilator/verilator.git /tmp/verilator-src \
    && cd /tmp/verilator-src \
    && autoconf \
    && ./configure --prefix=/usr/local \
    && make -j"$(nproc)" \
    && make install \
    && rm -rf /tmp/verilator-src

# Remove build-only dependencies of Verilator to reduce image size; keep git for actions/checkout
RUN apt-get update && apt-get purge -y --auto-remove \
    autoconf flex bison libfl-dev zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

RUN verilator --version
