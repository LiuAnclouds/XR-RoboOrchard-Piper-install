FROM ros:humble-ros-base

ENV DEBIAN_FRONTEND=noninteractive \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PYTHONUNBUFFERED=1 \
    ROS_DOMAIN_ID=2 \
    DISPLAY=:99 \
    XDG_RUNTIME_DIR=/tmp/vr-arm-real-runtime \
    QT_QPA_PLATFORM=xcb \
    QTWEBENGINE_DISABLE_SANDBOX=1 \
    BROWSER=/bin/true

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    can-utils \
    cmake \
    curl \
    dbus-x11 \
    iproute2 \
    libasound2 \
    libdbus-1-3 \
    libegl1 \
    libfontconfig1 \
    libfreetype6 \
    libgl1 \
    libglib2.0-0 \
    libgrpc++-dev \
    libnss3 \
    libprotobuf-dev \
    libre2-dev \
    libx11-6 \
    libx11-xcb1 \
    libxcb-cursor0 \
    libxcb-icccm4 \
    libxcb-image0 \
    libxcb-keysyms1 \
    libxcb-render-util0 \
    libxcb-xinerama0 \
    libxcb1 \
    libxkbcommon-x11-0 \
    libxkbcommon0 \
    nlohmann-json3-dev \
    pkg-config \
    procps \
    protobuf-compiler \
    python3-colcon-common-extensions \
    python3-dev \
    python3-pip \
    python3-venv \
    tmux \
    xvfb \
    && rm -rf /var/lib/apt/lists/*

ARG HOST_UID=1010
ARG HOST_GID=1010
RUN groupadd --gid "${HOST_GID}" vrarm \
    && useradd --uid "${HOST_UID}" --gid "${HOST_GID}" --create-home --shell /bin/bash vrarm

WORKDIR /workspace
USER vrarm
CMD ["sleep", "infinity"]
