# k8s

Kubernetes 클러스터 구축 및 운영 가이드 모음입니다.

## 클러스터 종류

| 클러스터 | 설치 스크립트 | 자동 설치 | 직접 설치 |
|---|---|---|---|
| EKS | eks/terrform | [eks-provion.md](docs/eks-provision.md) | -  |
| EKS | eks/gitops | [eks-provion.md](docs/eks-provision.md) | -  |
| k3s | k3 | [k3s-provision.md](docs/k3s-provision.md) | [k3s-install.md](docs/k3s-install.md) |
| kind | kind | [kind-provision.md](docs/kind-provision.md) | [kind-install.md](docs/kind-install.md) |

## 멀티 클러스터 관리

dev / stg / prd Kubernetes 클러스터 접근을 위한 AWS 네트워크 구성 가이드입니다.

| 항목 | 설치 스크립트 | 문서 |
|---|---|---|
| AWS Client VPN + TGW (Keycloak SAML, Hub-and-Spoke) | — | [vpn-tgw-provsion.md](docs/vpn-tgw-provsion.md) |

## 디렉토리 구조

```
eks/
├── terraform/   # EKS 클러스터 Terraform 구성
└── gitops/      # EKS GitOps 배포 구성
k3s/
├── provision/   # k3s 자동 설치 스크립트
└── servicemonitor/
kind/
├── provision/   # kind 자동 설치 스크립트
└── examples/
vpn-tgw/         # AWS Client VPN + TGW Terraform 구성
docs/            # 설치 가이드 문서
```
