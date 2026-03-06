"""TabPFN 모델 가중치 다운로드 (HF 토큰 인증 필요)"""
import os
from huggingface_hub import login

token = os.environ.get("HF_TOKEN", "")
if token:
    login(token=token)
    print(f"HuggingFace 인증 완료")

from tabpfn.model_loading import download_all_models, get_cache_dir

cache_dir = get_cache_dir()
print(f"Downloading models to: {cache_dir}")
download_all_models(cache_dir)
print("Done!")
