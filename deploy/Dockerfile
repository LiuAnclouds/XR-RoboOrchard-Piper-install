FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PYTHONUNBUFFERED=1

RUN apt-get update && apt-get install -y --no-install-recommends \
    bash \
    build-essential \
    ca-certificates \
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
    python3 \
    python3-dev \
    python3-pip \
    python3-venv \
    xvfb \
    && rm -rf /var/lib/apt/lists/*

COPY XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb /tmp/roboticsservice.deb

RUN dpkg-deb -x /tmp/roboticsservice.deb / \
    && rm /tmp/roboticsservice.deb

ARG HOST_UID=1010
ARG HOST_GID=1010

RUN groupadd --gid "${HOST_GID}" vrarm \
    && useradd --uid "${HOST_UID}" --gid "${HOST_GID}" --create-home --shell /bin/bash vrarm \
    && chown -R vrarm:vrarm /opt/apps/roboticsservice

ENV DISPLAY=:99 \
    XDG_RUNTIME_DIR=/tmp/vr-arm-runtime \
    QT_QPA_PLATFORM=xcb \
    QTWEBENGINE_DISABLE_SANDBOX=1 \
    BROWSER=/bin/true \
    PATH=/workspace/venv/bin:${PATH} \
    LD_LIBRARY_PATH=/opt/apps/roboticsservice:/opt/apps/roboticsservice/lib:/opt/apps/roboticsservice/SDK/x64:/workspace/build/pybind/lib \
    QT_PLUGIN_PATH=/opt/apps/roboticsservice/plugins \
    QML2_IMPORT_PATH=/opt/apps/roboticsservice/qml

USER vrarm
WORKDIR /workspace

CMD ["sleep", "infinity"]
