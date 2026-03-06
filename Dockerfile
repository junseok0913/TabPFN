# ============================================================
# 회사 폐쇄망 환경을 재현하는 Docker 이미지
#
# 회사 환경:
#   OS: Ubuntu 24.04
#   Python: 3.11
#   GPU: L40S (Driver 570.124.06)
#   torch: 2.6.0+cu124 (이미 설치됨)
#
# 이 이미지에서 할 일:
#   1) 회사와 동일한 base 환경 구성
#   2) tabpfn + 의존성 온라인 설치
#   3) 모델 가중치 다운로드
#   4) 오프라인 테스트 (네트워크 차단 후 검증)
# ============================================================
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8
ENV LC_ALL=C.UTF-8

# --- 회사 서버와 동일한 기본 환경 ---
RUN apt-get update && apt-get install -y --no-install-recommends \
    software-properties-common \
    && add-apt-repository -y ppa:deadsnakes/ppa \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
    python3.11 \
    python3.11-venv \
    python3.11-dev \
    libgomp1 \
    curl \
    && rm -rf /var/lib/apt/lists/*

RUN update-alternatives --install /usr/bin/python3 python3 /usr/bin/python3.11 1 && \
    update-alternatives --install /usr/bin/python python /usr/bin/python3.11 1

# pip 설치 (deadsnakes python3.11에는 pip 미포함)
RUN curl -sS https://bootstrap.pypa.io/get-pip.py | python3.11

RUN python -m pip install --upgrade pip setuptools wheel

# --- 회사에 이미 설치된 torch 2.6.0+cu124 재현 ---
RUN pip install  \
    torch==2.6.0+cu124 \
    --index-url https://download.pytorch.org/whl/cu124

# --- TabPFN 2.5 + 의존성 설치 (온라인) ---
COPY requirements.txt /tmp/requirements.txt
RUN pip install  -r /tmp/requirements.txt

# --- 모델 가중치 사전 다운로드 ---
ARG HF_TOKEN=""
ENV TABPFN_MODEL_CACHE_DIR=/opt/tabpfn_models
ENV HF_HOME=/opt/huggingface

COPY download_models.py /tmp/download_models.py
RUN if [ -n "$HF_TOKEN" ]; then \
    mkdir -p ${TABPFN_MODEL_CACHE_DIR} && \
    HF_TOKEN=${HF_TOKEN} python /tmp/download_models.py ; \
    else \
    echo 'WARNING: HF_TOKEN not provided, skipping model download'; \
    fi

# 토큰 제거
ENV HF_TOKEN=""

# --- 오프라인 모드 환경변수 ---
ENV HF_HUB_OFFLINE=1
ENV TRANSFORMERS_OFFLINE=1
ENV PYTORCH_CUDA_ALLOC_CONF=max_split_size_mb:512
ENV NVIDIA_VISIBLE_DEVICES=all
ENV NVIDIA_DRIVER_CAPABILITIES=compute,utility

WORKDIR /workspace
COPY verify_install.py /workspace/
COPY example_tabpfn.py /workspace/

CMD ["/bin/bash"]
