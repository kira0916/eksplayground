FROM ubuntu:noble-20240801

RUN apt update && apt install curl unzip wget vim git less bash-completion jq yq -y
RUN apt clean

# AWS CLI (latest v2)
RUN arch=$(arch) && \
    curl "https://awscli.amazonaws.com/awscli-exe-linux-${arch}.zip" -o "awscliv2.zip" && \
    unzip awscliv2.zip && \
    ./aws/install && \
    rm -rf ./aws awscliv2.zip

# Terraform 1.10.5 (현재 프로젝트 버전)
RUN arch=$(arch | sed s/aarch64/arm64/ | sed s/x86_64/amd64/) && \
    wget https://releases.hashicorp.com/terraform/1.10.5/terraform_1.10.5_linux_${arch}.zip && \
    unzip terraform_1.10.5_linux_${arch}.zip terraform && \
    mv terraform /usr/local/bin/ && \
    rm terraform_1.10.5_linux_${arch}.zip

# Kubectl 1.30.5 (EKS 1.34 호환)
RUN arch=$(arch | sed s/aarch64/arm64/ | sed s/x86_64/amd64/) && \
    curl -LO https://dl.k8s.io/release/v1.30.5/bin/linux/${arch}/kubectl && \
    install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl && \
    echo 'source /etc/profile.d/bash_completion.sh' >>~/.bashrc && \
    echo 'source <(kubectl completion bash)' >>~/.bashrc && \
    rm kubectl

# Helm 4.0.0 (latest stable)
RUN curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# aws-runas
RUN arch=$(arch | sed s/aarch64/arm64/ | sed s/x86_64/amd64/) && \
    wget https://github.com/mmmorris1975/aws-runas/releases/download/3.5.2/aws-runas-3.5.2-linux-${arch}.zip && \
    unzip aws-runas-3.5.2-linux-${arch}.zip && \
    chmod +x aws-runas && \
    mv aws-runas /usr/local/bin/ && \
    rm aws-runas-3.5.2-linux-${arch}.zip

# 터미널에서 한글 입력이 가능하도록 설정
RUN echo 'export LANG=C.UTF-8' >>~/.bashrc

# 컬러풀한 프롬프트 설정 (Docker 환경임을 명확히 표시)
RUN echo 'export PS1="\[\033[1;36m\]🐳 \[\033[1;32m\]\u@\h\[\033[0m\]:\[\033[1;34m\]\w\[\033[0m\]\\$ "' >>~/.bashrc

# AWS CLI 자동 완성
RUN echo 'complete -C '/usr/local/bin/aws_completer' aws' >>~/.bashrc

# Terraform 자동 완성
RUN terraform -install-autocomplete

WORKDIR /root

CMD [ "sleep", "infinity" ]
