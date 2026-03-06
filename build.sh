#!/bin/bash
# ============================================================
# Step 1: 회사 환경 재현 Docker 이미지 빌드 + 온라인 설치
#
# 사용법:
#   ./build.sh
#   ./build.sh --hf-token hf_xxxx
# ============================================================
set -euo pipefail

IMAGE_NAME="tabpfn-test"
HF_TOKEN=""

# .env에서 로드
if [ -f ".env" ]; then
    HF_TOKEN=$(grep -E '^HF_TOKEN=' .env | head -1 | cut -d'=' -f2- || true)
fi

while [[ $# -gt 0 ]]; do
    case $1 in
        --hf-token) HF_TOKEN="$2"; shift 2 ;;
        -h|--help)
            echo "Usage: $0 [--hf-token <token>]"
            exit 0 ;;
        *) echo "Unknown: $1"; exit 1 ;;
    esac
done

if [ -z "$HF_TOKEN" ]; then
    echo "[ERROR] HF_TOKEN 필요. (.env 또는 --hf-token)"
    exit 1
fi

echo "============================================"
echo " Step 1: Docker 이미지 빌드 (온라인 설치)"
echo "============================================"

docker build \
    --build-arg HF_TOKEN="${HF_TOKEN}" \
    -t "${IMAGE_NAME}" .

echo ""
echo " 빌드 완료: ${IMAGE_NAME}"
echo ""
echo " 다음 단계:"
echo "   ./test_offline.sh   (Step 2: 오프라인 테스트)"
