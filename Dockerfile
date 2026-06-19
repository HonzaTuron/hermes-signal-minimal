FROM alpine:latest

# Install dependencies for Hermes Agent, signal-cli, and process management
RUN apk add --no-cache \
        bash \
        curl \
        git \
        python3 \
        py3-pip \
        nodejs \
        npm \
        ripgrep \
        ffmpeg \
        tar \
        gcompat \
        openjdk25 --repository=http://dl-cdn.alpinelinux.org/alpine/edge/testing/

# Install Antigravity CLI (agy)
# Falling back across package managers depending on internal distribution
RUN npm install -g @google/antigravity-cli || pip install --break-system-packages antigravity-cli || true

# Prepare /data directory for Railway Volumes
RUN mkdir -p /data
VOLUME ["/data"]

# Install Hermes Agent (Root-mode layout matching FHS)
# Point Hermes data to the persistent volume
ENV HERMES_HOME=/data/hermes
RUN curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash -s -- --skip-browser

# Install signal-cli
RUN VERSION=$(curl -Ls -o /dev/null -w %{url_effective} https://github.com/AsamK/signal-cli/releases/latest | sed 's/^.*\/v//') && \
    curl -L -O "https://github.com/AsamK/signal-cli/releases/download/v${VERSION}/signal-cli-${VERSION}.tar.gz" && \
    tar xf "signal-cli-${VERSION}.tar.gz" -C /opt && \
    ln -sf "/opt/signal-cli-${VERSION}/bin/signal-cli" /usr/local/bin/ && \
    rm "signal-cli-${VERSION}.tar.gz"

# Set up Environment Variables for Railway and Hermes configuration
ENV SIGNAL_HTTP_URL=http://127.0.0.1:8080
ENV SIGNAL_ACCOUNT=+1234567890
ENV SIGNAL_ALLOWED_USERS=+1234567890,+0987654321
ENV PORT=8080

# Railway routes traffic to the container via $PORT, expose it
EXPOSE $PORT

# Create a startup script to run both signal-cli daemon and hermes gateway concurrently
# Note: Using --config /data/signal-cli to persist signal-cli account data on the volume
RUN echo '#!/bin/bash' > /app-start.sh && \
    echo 'mkdir -p /data/signal-cli' >> /app-start.sh && \
    echo 'echo "Starting signal-cli daemon for account ${SIGNAL_ACCOUNT}..."' >> /app-start.sh && \
    echo 'signal-cli --config /data/signal-cli --account ${SIGNAL_ACCOUNT} daemon --http 127.0.0.1:8080 & ' >> /app-start.sh && \
    echo 'echo "Waiting for signal-cli daemon to boot..."' >> /app-start.sh && \
    echo 'sleep 5' >> /app-start.sh && \
    echo 'echo "Starting Hermes Gateway..."' >> /app-start.sh && \
    echo 'hermes gateway' >> /app-start.sh && \
    chmod +x /app-start.sh

# Default command to start the services
CMD ["/app-start.sh"]
