#!/bin/bash
# ============================================================
# Step 2: 오프라인 테스트 (네트워크 차단)
#
# Docker 안에서 네트워크를 끊고 TabPFN이 동작하는지 확인합니다.
# 이게 통과하면 = 회사 폐쇄망에서도 동작한다는 뜻
#
# 사용법:
#   ./test_offline.sh
#   ./test_offline.sh --shell   (디버깅용 대화형 셸)
# ============================================================
set -euo pipefail

IMAGE_NAME="tabpfn-test"

if ! docker image inspect "${IMAGE_NAME}" &>/dev/null; then
    echo "[ERROR] 이미지 '${IMAGE_NAME}'가 없습니다. 먼저 ./build.sh 실행"
    exit 1
fi

if [ "${1:-}" = "--shell" ]; then
    echo "디버깅 모드: 네트워크 차단 + 대화형 셸"
    docker run -it --gpus all --network none "${IMAGE_NAME}" bash
    exit 0
fi

echo "============================================"
echo " Step 2: 오프라인 테스트 (--network none)"
echo "============================================"
echo ""

docker run --rm --gpus all --network none "${IMAGE_NAME}" \
    bash -c '
    echo "=== 네트워크 차단 확인 ==="
    if python -c "import urllib.request; urllib.request.urlopen(\"http://8.8.8.8\", timeout=2)" 2>/dev/null; then
        echo "[FAIL] 네트워크가 열려있습니다!"
        exit 1
    fi
    echo "[OK] 네트워크 차단됨"
    echo ""

    echo "=== 설치 검증 ==="
    python /workspace/verify_install.py
    echo ""

    echo "=== TabPFN 분류/회귀 테스트 ==="
    python /workspace/example_tabpfn.py
    '

if [ $? -eq 0 ]; then
    echo ""
    echo "============================================"
    echo " [PASS] 오프라인 테스트 통과!"
    echo "============================================"
    echo ""
    echo " 다음 단계:"
    echo "   ./extract_packages.sh   (Step 3: 패키지 파일 추출)"
else
    echo ""
    echo "============================================"
    echo " [FAIL] 테스트 실패. 디버깅:"
    echo "   ./test_offline.sh --shell"
    echo "============================================"
    exit 1
fi
