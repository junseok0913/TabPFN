#!/bin/bash
# ============================================================
# Step 3: 검증된 패키지를 wheel 파일로 추출
#
# Docker 컨테이너 안에서 pip download를 실행하여
# 회사 서버와 동일한 환경(Python 3.11 / Linux x86_64)의
# wheel 파일을 정확히 받습니다.
#
# 결과물: offline_packages/
#   ├── packages/               .whl 파일들
#   ├── models/                 모델 가중치 (.ckpt)
#   ├── requirements_frozen.txt 검증된 정확한 버전 목록
#   └── install.sh              회사에서 실행할 설치 스크립트
# ============================================================
set -euo pipefail

IMAGE_NAME="tabpfn-test"
OUT_DIR="offline_packages"
PKG_DIR="${OUT_DIR}/packages"
MODEL_DIR="${OUT_DIR}/models"

if ! docker image inspect "${IMAGE_NAME}" &>/dev/null; then
    echo "[ERROR] 이미지 '${IMAGE_NAME}'가 없습니다. 먼저 ./build.sh 실행"
    exit 1
fi

echo "============================================"
echo " Step 3: 검증된 패키지 wheel 추출"
echo "============================================"

rm -rf "${OUT_DIR}"
mkdir -p "${PKG_DIR}" "${MODEL_DIR}"

# ---- 1) Docker 안에서 pip freeze → 필터링 → pip download ----
echo ""
echo "[1/3] Docker 컨테이너 안에서 wheel 다운로드..."

docker run --rm -v "$(pwd)/${PKG_DIR}:/output" "${IMAGE_NAME}" \
    bash -c '
    set -e

    # pip freeze에서 torch/nvidia/triton + 시스템 패키지 제외
    # (torch 2.6.0+cu124는 회사에 이미 설치됨, nvcc 불필요)
    pip freeze | grep -vE "^(torch==|nvidia-|triton==|dbus-python|PyGObject|python-apt|ubuntu-|command-not-found|distro-info|httplib2|launchpadlib|lazr|wadllib|netifaces|systemd-python)" \
        > /tmp/requirements_frozen.txt

    echo "=== 다운로드 대상 패키지 (torch/nvidia 제외) ==="
    cat /tmp/requirements_frozen.txt
    echo ""

    echo "=== wheel 다운로드 ==="
    pip download \
        -r /tmp/requirements_frozen.txt \
        -d /output \
        --no-deps

    echo ""
    echo "=== 다운로드 완료 ==="
    WHL_COUNT=$(ls -1 /output/*.whl 2>/dev/null | wc -l)
    echo "${WHL_COUNT}개 .whl 파일"

    # frozen 목록 내보내기
    cp /tmp/requirements_frozen.txt /output/
    '

# frozen 목록 이동
mv "${PKG_DIR}/requirements_frozen.txt" "${OUT_DIR}/requirements_frozen.txt"

PKG_COUNT=$(ls -1 "${PKG_DIR}"/ 2>/dev/null | wc -l)
echo "  다운로드된 파일: ${PKG_COUNT}개"

# ---- 2) 모델 가중치 복사 (Docker에서 꺼내기) ----
echo ""
echo "[2/3] 모델 가중치 추출..."

CONTAINER_ID=$(docker create "${IMAGE_NAME}")
docker cp "${CONTAINER_ID}:/opt/tabpfn_models/." "${MODEL_DIR}/" 2>/dev/null || true
docker rm "${CONTAINER_ID}" > /dev/null

CKPT_COUNT=$(find "${MODEL_DIR}" -name "*.ckpt" 2>/dev/null | wc -l)
echo "  모델 파일: ${CKPT_COUNT}개 .ckpt"

# ---- 3) 설치 스크립트 + 부속 파일 ----
echo ""
echo "[3/3] 설치 스크립트 생성..."

cat > "${OUT_DIR}/install.sh" << 'EOF'
#!/bin/bash
# ============================================================
# TabPFN 2.5 오프라인 설치 (회사 폐쇄망 서버에서 실행)
#
# 사전 조건: Python 3.11, torch 2.6.0+cu124 이미 설치됨
#
# 사용법:
#   cd offline_packages
#   ./install.sh              # pip install --user
#   ./install.sh --venv venv  # 가상환경에 설치
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PKG_DIR="${SCRIPT_DIR}/packages"
MODEL_DIR="${SCRIPT_DIR}/models"
PIP_OPTS="--user"
VENV_NAME=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --venv) VENV_NAME="$2"; shift 2 ;;
        -h|--help)
            echo "Usage: $0 [--venv <name>]"
            exit 0 ;;
        *) echo "Unknown: $1"; exit 1 ;;
    esac
done

echo "============================================"
echo " TabPFN 2.5 오프라인 설치"
echo "============================================"
python3 --version
python3 -c "import torch; print(f'torch: {torch.__version__}')"

if [ -n "$VENV_NAME" ]; then
    echo ""
    echo "[1/3] 가상환경 생성: ${VENV_NAME}"
    python3 -m venv --system-site-packages "${VENV_NAME}"
    source "${VENV_NAME}/bin/activate"
    PIP_OPTS=""
fi

echo ""
echo "[2/3] 패키지 설치 (오프라인, torch 제외)..."
pip install ${PIP_OPTS} \
    --no-index \
    --find-links "${PKG_DIR}" \
    -r "${SCRIPT_DIR}/requirements_frozen.txt"

echo ""
echo "[3/3] 모델 가중치 배치..."
CACHE_DIR="${HOME}/.cache/tabpfn"
mkdir -p "${CACHE_DIR}"
find "${MODEL_DIR}" -name "*.ckpt" -exec cp -v {} "${CACHE_DIR}/" \;

CKPT_COUNT=$(find "${CACHE_DIR}" -name "*.ckpt" | wc -l)
echo "  → ${CACHE_DIR}/ (${CKPT_COUNT}개 .ckpt)"

echo ""
echo "============================================"
echo " 설치 완료!"
echo "============================================"
echo ""
echo " ~/.bashrc에 추가:"
echo '   export HF_HUB_OFFLINE=1'
echo '   export TRANSFORMERS_OFFLINE=1'
echo '   export PYTORCH_CUDA_ALLOC_CONF="max_split_size_mb:512"'
echo ""
echo " 검증:"
echo "   python3 -c \"from tabpfn import TabPFNClassifier; print('OK')\""
EOF

chmod +x "${OUT_DIR}/install.sh"
cp verify_install.py "${OUT_DIR}/"
cp example_tabpfn.py "${OUT_DIR}/"

# ---- 결과 요약 ----
echo ""
TOTAL_SIZE=$(du -sh "${OUT_DIR}" | cut -f1)
PKG_SIZE=$(du -sh "${PKG_DIR}" | cut -f1)
MODEL_SIZE=$(du -sh "${MODEL_DIR}" 2>/dev/null | cut -f1 || echo "0")

echo "============================================"
echo " 추출 완료!"
echo "============================================"
echo ""
echo " ${OUT_DIR}/"
echo "   ├── packages/               ${PKG_SIZE} (wheel 파일)"
echo "   ├── models/                 ${MODEL_SIZE} (모델 가중치)"
echo "   ├── requirements_frozen.txt (검증된 버전 목록)"
echo "   ├── install.sh              (설치 스크립트)"
echo "   ├── verify_install.py"
echo "   └── example_tabpfn.py"
echo "   합계: ${TOTAL_SIZE}"
echo ""
echo " 다음 단계:"
echo "   tar czf offline_packages.tar.gz offline_packages/"
echo "   → USB로 회사 서버에 복사"
echo ""
echo " 회사에서:"
echo "   tar xzf offline_packages.tar.gz"
echo "   cd offline_packages"
echo "   ./install.sh --venv venv"
echo "   source venv/bin/activate"
echo "   python verify_install.py"
echo "   python example_tabpfn.py"
