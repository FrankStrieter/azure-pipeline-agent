FROM ubuntu:26.04
ENV TZ=Europe/Berlin
ENV AGENT_ALLOW_RUNASROOT="true"
# Since Ubuntu 23.04 pip refuses to install into the system python (PEP 668), keep "pip install" working in pipelines
ENV PIP_BREAK_SYSTEM_PACKAGES=1
RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

RUN DEBIAN_FRONTEND=noninteractive apt-get update
RUN DEBIAN_FRONTEND=noninteractive apt-get upgrade -y



RUN DEBIAN_FRONTEND=noninteractive apt-get update && apt-get install -y -qq --no-install-recommends \
    apt-transport-https \
    apt-utils \
    ca-certificates \
    curl \
    fontconfig \
    git \
    git-lfs \
    iputils-ping \
    jq \
    lsb-release \
    gnupg \
    software-properties-common \
    python3-pip \
    tzdata \
    wget \
    zip \
    unzip

RUN git lfs install --system

# System dependencies for Cypress (https://on.cypress.io/required-dependencies), package names for Ubuntu 24.04 and later.
# Without them Cypress stops with "spawn Xvfb ENOENT". Installed with recommends, as verified on the running agents.
RUN DEBIAN_FRONTEND=noninteractive apt-get update && apt-get install -y -qq \
    libgtk2.0-0t64 \
    libgtk-3-0t64 \
    libgbm-dev \
    libnotify-dev \
    libnss3 \
    libxss1 \
    libasound2t64 \
    libxtst6 \
    xauth \
    xvfb

RUN DEBIAN_FRONTEND=noninteractive mkdir -p /etc/apt/keyrings && \
 curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg && \
 wget -q "https://packages.microsoft.com/config/ubuntu/$(lsb_release -rs)/packages-microsoft-prod.deb" && \
 dpkg -i packages-microsoft-prod.deb && \
 echo \
   "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
   $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null

RUN DEBIAN_FRONTEND=noninteractive apt-get update && apt-get install -y -qq --no-install-recommends \
  docker-ce docker-ce-cli containerd.io docker-compose-plugin docker-buildx-plugin powershell

# Ubuntu's own git package lags behind upstream, the git-core PPA provides the current stable release
RUN DEBIAN_FRONTEND=noninteractive add-apt-repository -y ppa:git-core/ppa && \
  apt-get update && apt-get install -y -qq --no-install-recommends git


RUN curl -sL https://aka.ms/InstallAzureCLIDeb | bash

RUN pwsh -c "Install-Module -Name Az -Force" && pwsh -c "Install-Module -Name SqlServer -Force"

RUN echo "openssl_conf = default_conf\n\n\
[default_conf]\n\
ssl_conf = ssl_sect\n\n\
[ssl_sect]\nsystem_default = system_default_sect\n\n\
[system_default_sect]\n\
CipherString = ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-SHA384:ECDHE-ECDSA-AES128-SHA256:ECDHE-RSA-AES256-SHA384:ECDHE-RSA-AES128-SHA256\n\
$(cat /etc/ssl/openssl.cnf)" > /etc/ssl/openssl.cnf

RUN sed -i 's/DEFAULT@SECLEVEL=2/DEFAULT@SECLEVEL=1/g' /etc/ssl/openssl.cnf
RUN sed -i 's/DEFAULT@SECLEVEL=2/DEFAULT@SECLEVEL=1/g' /usr/lib/ssl/openssl.cnf

# Can be 'linux-x64', 'linux-arm64', 'linux-arm', 'rhel.6-x64'.
ENV TARGETARCH=linux-x64

WORKDIR /azp

COPY ./start.sh .
COPY ./cache-images.s? .
RUN test -f ./cache-images.sh && chmod 755 ./cache-images.sh || echo 'no cached images are used'
RUN chmod 755 ./start.sh

# Keep the inner docker data off the container's overlayfs (overlay on overlay breaks image pulls and container starts)
VOLUME /var/lib/docker

ENTRYPOINT [ "./start.sh" ]
