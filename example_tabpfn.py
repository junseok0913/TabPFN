#!/usr/bin/env python3
"""
TabPFN 2.5 동작 확인 예제
폐쇄 환경에서 GPU 추론이 정상 동작하는지 테스트합니다.
"""
from sklearn.datasets import make_classification, make_regression
from sklearn.model_selection import train_test_split
from sklearn.metrics import accuracy_score, mean_squared_error

from tabpfn import TabPFNClassifier, TabPFNRegressor


def test_classification():
    """분류 테스트"""
    print("\n[Classification Test]")
    X, y = make_classification(
        n_samples=500,
        n_features=20,
        n_informative=10,
        n_classes=3,
        random_state=42,
    )
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, random_state=42
    )

    clf = TabPFNClassifier()
    clf.fit(X_train, y_train)
    y_pred = clf.predict(X_test)
    acc = accuracy_score(y_test, y_pred)
    print(f"  Accuracy: {acc:.4f}")
    print(f"  Samples: train={len(X_train)}, test={len(X_test)}")
    print(f"  Features: {X.shape[1]}")
    print(f"  Classes: {len(set(y))}")
    return acc


def test_regression():
    """회귀 테스트"""
    print("\n[Regression Test]")
    X, y = make_regression(
        n_samples=500,
        n_features=20,
        n_informative=10,
        noise=0.1,
        random_state=42,
    )
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, random_state=42
    )

    reg = TabPFNRegressor()
    reg.fit(X_train, y_train)
    y_pred = reg.predict(X_test)
    mse = mean_squared_error(y_test, y_pred)
    print(f"  MSE: {mse:.4f}")
    print(f"  Samples: train={len(X_train)}, test={len(X_test)}")
    print(f"  Features: {X.shape[1]}")
    return mse


if __name__ == "__main__":
    print("=" * 50)
    print("TabPFN 2.5 - Functional Verification")
    print("=" * 50)

    import torch
    print(f"\nDevice: {'CUDA - ' + torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'CPU'}")
    print(f"PyTorch: {torch.__version__}")

    acc = test_classification()
    mse = test_regression()

    print("\n" + "=" * 50)
    print("Verification Complete!")
    print(f"  Classification accuracy: {acc:.4f}")
    print(f"  Regression MSE: {mse:.4f}")
    print("=" * 50)
