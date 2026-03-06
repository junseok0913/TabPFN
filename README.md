# TabPFN 2.5 폐쇄망 이관 프로젝트

회사 폐쇄망 서버(Ubuntu 24.04 + Python 3.11 + torch 2.6.0+cu124 + L40S)에
TabPFN 2.5를 설치하기 위한 오프라인 패키지를 준비합니다.

## 회사 서버 환경 (이미 설치됨)

| 항목 | 사양 |
|------|------|
| OS | Ubuntu 24.04 |
| Python | 3.11 |
| PyTorch | 2.6.0+cu124 (설치됨) |
| GPU (운영) | L40S, Driver 570.124.06 |
| GPU (개발) | V100, Driver 580.65.06 |

## 사전 준비

```bash
cp .env.example .env
# HF_TOKEN=hf_xxxx 입력
```

## 전체 순서

```
Step 1: ./build.sh           Docker로 회사 환경 재현 + tabpfn 온라인 설치
           ↓
Step 2: ./test_offline.sh    네트워크 차단 후 오프라인 동작 테스트
           ↓
Step 3: ./extract_packages.sh 검증된 패키지를 wheel 파일로 추출
           ↓
Step 4: tar czf offline_packages.tar.gz offline_packages/
           ↓
Step 5: USB로 회사 서버에 복사
           ↓
Step 6: (회사) ./install.sh --venv venv
```
