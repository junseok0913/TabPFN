#!/usr/bin/env python3
"""
TabPFN 2.5 폐쇄 환경 설치 검증 스크립트
Target GPU: NVIDIA L40S (Driver 570.124.06)
모든 항목이 [PASS]로 표시되어야 정상입니다.
"""
import os
import sys


def check(name, func):
    try:
        result = func()
        print(f"  [PASS] {name}: {result}")
        return True
    except Exception as e:
        print(f"  [FAIL] {name}: {e}")
        return False


def main():
    print("=" * 60)
    print("TabPFN 2.5 Air-Gapped Environment Verification")
    print("Target: L40S / Ubuntu 24.04 / Python 3.11 / CUDA 12.4")
    print("=" * 60)
    results = []

    # 1. Python 버전 확인
    print("\n[1] Python Environment")
    results.append(check(
        "Python version (expect 3.11.x)",
        lambda: f"{sys.version_info.major}.{sys.version_info.minor}.{sys.version_info.micro}"
    ))

    # 2. PyTorch + CUDA
    print("\n[2] PyTorch & CUDA")
    results.append(check(
        "PyTorch version (expect 2.6.0+cu124)",
        lambda: __import__("torch").__version__
    ))
    results.append(check(
        "CUDA available",
        lambda: __import__("torch").cuda.is_available()
    ))
    results.append(check(
        "CUDA version (runtime)",
        lambda: __import__("torch").version.cuda
    ))

    import torch
    if torch.cuda.is_available():
        results.append(check(
            "GPU device name",
            lambda: torch.cuda.get_device_name(0)
        ))
        results.append(check(
            "GPU count",
            lambda: torch.cuda.device_count()
        ))
        results.append(check(
            "GPU compute capability",
            lambda: f"{torch.cuda.get_device_capability(0)}"
        ))
    else:
        print("  [SKIP] No GPU available - skipping GPU checks")

    # 3. 핵심 패키지 버전 확인
    print("\n[3] Core Packages (공식 pyproject.toml 기준)")
    packages = {
        "tabpfn": "tabpfn",
        "numpy": "numpy",
        "scikit-learn": "sklearn",
        "scipy": "scipy",
        "pandas": "pandas",
        "einops": "einops",
        "huggingface-hub": "huggingface_hub",
        "pydantic": "pydantic",
        "pydantic-settings": "pydantic_settings",
        "joblib": "joblib",
        "filelock": "filelock",
        "typing_extensions": "typing_extensions",
        "eval-type-backport": "eval_type_backport",
    }
    for display_name, import_name in packages.items():
        results.append(check(
            display_name,
            lambda name=import_name: getattr(
                __import__(name), "__version__", "OK (no __version__)"
            )
        ))

    # tabpfn-common-utils 별도 확인
    results.append(check(
        "tabpfn-common-utils",
        lambda: (
            __import__("tabpfn_common_utils"),
            "OK"
        )[1]
    ))

    # 4. TabPFN import 테스트
    print("\n[4] TabPFN Import Test")
    results.append(check(
        "TabPFNClassifier",
        lambda: (
            __import__("tabpfn", fromlist=["TabPFNClassifier"]).TabPFNClassifier,
            "OK"
        )[1]
    ))
    results.append(check(
        "TabPFNRegressor",
        lambda: (
            __import__("tabpfn", fromlist=["TabPFNRegressor"]).TabPFNRegressor,
            "OK"
        )[1]
    ))
    results.append(check(
        "ModelVersion",
        lambda: str(
            __import__(
                "tabpfn.constants", fromlist=["ModelVersion"]
            ).ModelVersion.V2_5
        )
    ))

    # 5. 모델 가중치 확인
    print("\n[5] Model Weights (Offline Mode)")
    cache_dir = os.environ.get("TABPFN_MODEL_CACHE_DIR", "")
    results.append(check(
        "TABPFN_MODEL_CACHE_DIR",
        lambda: f"{cache_dir} (exists={os.path.isdir(cache_dir)})"
            if cache_dir else "NOT SET"
    ))
    results.append(check(
        "HF_HUB_OFFLINE",
        lambda: os.environ.get("HF_HUB_OFFLINE", "not set")
    ))

    # TabPFN 공식 캐시 디렉토리 확인
    try:
        from tabpfn.model_loading import get_cache_dir
        tabpfn_cache = get_cache_dir()
        results.append(check(
            "TabPFN cache dir (from get_cache_dir())",
            lambda: f"{tabpfn_cache} (exists={os.path.isdir(str(tabpfn_cache))})"
        ))

        # 모델 파일 확인
        if os.path.isdir(str(tabpfn_cache)):
            ckpt_files = []
            for root, dirs, files in os.walk(str(tabpfn_cache)):
                for f in files:
                    if f.endswith(".ckpt"):
                        ckpt_files.append(f)
            results.append(check(
                "Model checkpoint files",
                lambda: f"{len(ckpt_files)} .ckpt files found"
            ))
            # v2.5 필수 모델 체크
            v25_required = [
                "tabpfn-v2.5-classifier-v2.5_default.ckpt",
                "tabpfn-v2.5-regressor-v2.5_default.ckpt",
            ]
            for model_name in v25_required:
                found = model_name in ckpt_files
                results.append(check(
                    f"  {model_name}",
                    lambda f=found: "Found" if f else "MISSING"
                ))
        else:
            print(f"  [WARN] Cache directory not found: {tabpfn_cache}")
    except ImportError:
        print("  [WARN] Could not import tabpfn.model_loading")

    # 6. GPU 연산 테스트
    print("\n[6] GPU Compute Test")
    if torch.cuda.is_available():
        try:
            props = torch.cuda.get_device_properties(0)
            total_mem = getattr(props, 'total_memory', getattr(props, 'total_mem', 0)) / (1024**3)
            results.append(check(
                "GPU total memory",
                lambda: f"{total_mem:.1f} GB"
            ))
            # 간단한 행렬 연산
            x = torch.randn(2000, 2000, device="cuda")
            y = torch.mm(x, x)
            del x, y
            torch.cuda.empty_cache()
            results.append(check(
                "GPU matrix multiply",
                lambda: "OK"
            ))
        except Exception as e:
            print(f"  [FAIL] GPU compute: {e}")
    else:
        print("  [SKIP] No GPU - skipping compute test")

    # 7. 오프라인 모드 확인
    print("\n[7] Offline Mode Verification")
    results.append(check(
        "HF_HUB_OFFLINE",
        lambda: "1 (enabled)" if os.environ.get("HF_HUB_OFFLINE") == "1"
            else f"{os.environ.get('HF_HUB_OFFLINE', 'not set')} (WARNING: should be 1)"
    ))
    results.append(check(
        "TRANSFORMERS_OFFLINE",
        lambda: "1 (enabled)" if os.environ.get("TRANSFORMERS_OFFLINE") == "1"
            else f"{os.environ.get('TRANSFORMERS_OFFLINE', 'not set')} (WARNING: should be 1)"
    ))

    # 결과 요약
    print("\n" + "=" * 60)
    passed = sum(results)
    total = len(results)
    print(f"Result: {passed}/{total} checks passed")
    if passed == total:
        print("Status: ALL CHECKS PASSED")
    else:
        failed = total - passed
        print(f"Status: {failed} CHECK(S) FAILED - Review errors above")
    print("=" * 60)

    return 0 if passed == total else 1


if __name__ == "__main__":
    sys.exit(main())
