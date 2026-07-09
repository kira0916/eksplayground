# EKS Playground

AWS EKS 기반 Kubernetes 클러스터 with GitOps, 모니터링, 자동 스케일링

## ⚙️ 실행 전 설정

작업 종료 시 비용 절감을 위해 다음 리소스를 0으로 설정:
- Karpenter NodePool/EC2NodeClass 삭제: `kubectl delete -f k8s-manifests/karpenter/`
- CoreDNS replicas: `kubectl scale deployment coredns --replicas=0 -n kube-system`
- Karpenter replicas: `eks-terraform/karpenter.tf`에서 `replicas: 0`으로 설정 후 `terraform apply`

재시작 시 역순으로 복구:
- Karpenter replicas 복구 후 `terraform apply`
- CoreDNS replicas 복구
- NodePool/EC2NodeClass 배포: `kubectl apply -f k8s-manifests/karpenter/ec2nodeclass.yaml -f k8s-manifests/karpenter/nodepool.yaml`

## 🏗️ 아키텍처

![EKS Playground Architecture](EKS_Infra.png)

## 🚀 주요 기능

### 인프라
- **EKS 1.35**: Fargate + Karpenter 자동 스케일링
- **VPC**: 3-AZ 구성 (Private/Public Subnets)
- **Karpenter**: 워크로드 기반 자동 노드 프로비저닝 (t3.medium, On-Demand/Spot)
- **S3 Gateway Endpoint**: NAT Gateway 비용 절감

### GitOps & 배포
- **ArgoCD**: Git 기반 자동 배포
- **AWS Load Balancer Controller**: ALB/NLB 자동 생성
- **ExternalDNS**: Route53 자동 DNS 관리

### 모니터링 & 관찰성
- **Prometheus + Grafana**: 메트릭 수집 및 시각화
- **Thanos**: 장기 메트릭 저장 (S3)
- **AlertManager**: 알림 관리
- **Kubecost**: 클러스터 비용 분석

### 보안 & 인증
- **Keycloak**: IAM/SSO 솔루션 (ArgoCD OIDC 연동)
- **ACM**: SSL/TLS 인증서 자동 관리
- **IRSA**: Pod별 세밀한 IAM 권한 제어

## 📦 배포된 서비스

| 서비스 | URL | 설명 |
|--------|-----|------|
| ArgoCD | https://argocd.heeyun.net | GitOps 배포 |
| Grafana | https://grafana.heeyun.net | 모니터링 대시보드 |
| Prometheus | https://prometheus.heeyun.net | 메트릭 수집 |
| Thanos | https://thanos.heeyun.net | 장기 메트릭 조회 |
| Kubecost | https://kubecost.heeyun.net | 비용 분석 |
| Keycloak | https://keycloak.heeyun.net | IAM/SSO |
| Demo App | https://demo.heeyun.net | ArgoCD 배포 예제 |

## 🐳 개발 환경

Dev Container 사용 (Terraform, kubectl, Helm, AWS CLI 포함)

```bash
# 컨테이너 접속 후 EKS 인증
aws eks update-kubeconfig --region ap-northeast-2 --name dev-cluster
```

## � Karpenter 자동 스케일링

### 주요 특징
- **자동 노드 프로비저닝**: Pod 스케줄링 실패 시 자동으로 노드 생성
- **비용 최적화**: Spot 인스턴스 활용 (최대 70% 절감)
- **자동 정리**: 미사용 노드 1분 후 자동 제거
- **다중 AZ**: ap-northeast-2a/b/c 지원

### 구성
- **인스턴스 타입**: t3.medium (2 vCPU, 4GB RAM)
- **용량 타입**: On-Demand, Spot
- **실행 환경**: Fargate (Karpenter, CoreDNS)
- **인증 방식**: IRSA (IAM Roles for Service Accounts)

### ⚠️ Fargate 주의사항

**Pod Identity vs IRSA**:
- ❌ Pod Identity는 Fargate에서 지원하지 않음 (Pod Identity Agent는 DaemonSet이라 Fargate 노드에 배포 불가)
- ✅ Karpenter 모듈의 컨트롤러 IAM Role을 IRSA(OIDC) 신뢰 정책으로 재사용
- `create_pod_identity_association = false`로 Pod Identity 비활성화
- `iam_role_override_assume_policy_documents`로 컨트롤러 Role의 신뢰 정책을 OIDC(`sts:AssumeRoleWithWebIdentity`)로 덮어씀
- 모듈이 생성한 컨트롤러 Role ARN을 Helm values의 `serviceAccount.annotations`에 주입
- `enable_inline_policy = true`: v21 컨트롤러 정책이 관리형 정책 한도(6144자)를 초과하므로 인라인 정책(10240자) 사용

**DNS 설정**:
- CoreDNS는 Fargate에서 실행
- Karpenter는 `dnsPolicy: Default` 필수
- Replicas: 1 (테스트 환경)

## 📊 리소스 사용량

### 주요 Pod 리소스

| Pod | CPU 요청 | 메모리 요청 | 비고 |
|-----|----------|------------|------|
| Prometheus | 500m | 1Gi | PVC 20Gi |
| Keycloak | 500m | 512Mi | - |
| Kubecost | 200m | 512Mi | PVC 10Gi |
| ArgoCD Controller | 250m | 256Mi | - |
| Thanos Store | 200m | 512Mi | - |

> 시스템 Pod (kube-proxy, coredns, aws-node 등)는 별도로 약 1 vCPU, 1GB RAM 사용

## 📁 프로젝트 구조

```
.
├── backend-setup/              # Terraform 백엔드 (S3 + DynamoDB)
├── eks-terraform/              # EKS 인프라 코드
│   ├── main.tf                 # Provider 설정
│   ├── vpc.tf                  # VPC, 서브넷
│   ├── eks.tf                  # EKS 클러스터, Fargate
│   ├── karpenter.tf            # Karpenter 자동 스케일링
│   ├── argocd.tf               # ArgoCD GitOps
│   ├── prometheus.tf           # 모니터링 스택
│   ├── thanos.tf               # 장기 메트릭 저장
│   ├── keycloak.tf             # IAM/SSO
│   ├── kubecost.tf             # 비용 분석
│   └── helm-values/            # Helm 차트 설정
└── k8s-manifests/              # Kubernetes 매니페스트
    ├── argocd-apps/            # ArgoCD Application
    ├── simple-webpage/         # 데모 앱
    └── karpenter/              # Karpenter NodePool/EC2NodeClass
```

## 🔄 ArgoCD GitOps

### Private Git 저장소 연동

```bash
# GitHub Personal Access Token 생성 (repo 권한)
kubectl create secret generic private-repo \
  --from-literal=type=git \
  --from-literal=url=https://github.com/kira0916/eksplayground.git \
  --from-literal=username=kira0916 \
  --from-literal=password=<GITHUB_TOKEN> \
  --namespace=argocd

# ArgoCD 라벨 추가
kubectl label secret private-repo -n argocd \
  argocd.argoproj.io/secret-type=repository --overwrite
```

### GitOps 워크플로우

1. 코드 수정: `k8s-manifests/simple-webpage/`
2. Git 커밋 & 푸시
3. ArgoCD 자동 배포 (약 3분)

## 📝 버전 정보

### Terraform Provider & 모듈
- **AWS Provider**: `~> 6.0` (6.54.0)
- **EKS Module** (terraform-aws-modules/eks/aws): `~> 21.0` (21.24.0)
- **VPC Module** (terraform-aws-modules/vpc/aws): `~> 5.0`

> v21 EKS 모듈은 인자명이 변경됨: `cluster_name` → `name`, `cluster_version` → `kubernetes_version`, `cluster_endpoint_public_access` → `endpoint_public_access`, `cluster_addons` → `addons`, `cluster_enabled_log_types` → `enabled_log_types`

### 핵심 컴포넌트
- **Kubernetes**: 1.35
- **Karpenter**: 1.8.5
- **ArgoCD**: 8.5.7
- **Prometheus Stack**: 82.4.0
- **Thanos**: 17.3.0 (Image: v0.39.2)
- **Kubecost**: 2.8.0
- **Keycloak Chart**: 25.2.0 (Image: 26.3.2-debian-12-r2)

### EKS Addons
- CoreDNS: v1.13.2-eksbuild.1
- kube-proxy: v1.35.0-eksbuild.2
- VPC CNI: v1.21.1-eksbuild.3
- EBS CSI Driver: v1.56.0-eksbuild.1
- Pod Identity Agent: v1.3.10-eksbuild.2
- ExternalDNS: v0.20.0-eksbuild.3

> 모든 버전은 `eks-terraform/terraform.tfvars`에서 중앙 관리

## 🔐 보안

- **SSL/TLS**: ACM 자동 갱신 인증서 (`*.heeyun.net`)
- **IAM**: IRSA로 Pod별 세밀한 권한 제어
- **네트워크**: Private Subnet에 워커 노드 배치
- **인증**: Keycloak 중앙 집중식 IAM/SSO

### Keycloak 이미지 버전 관리

**현재 구성:**
- **Chart 버전**: 25.2.0 (Bitnami)
- **이미지**: `docker.io/bitnamilegacy/keycloak:26.3.2-debian-12-r2`
- **관리 방식**: `variables.tf`에서 `keycloak_image_tag` 변수로 중앙 관리

**중요 사항:**
- Bitnami는 2025년 8월 28일부터 무료 이미지 업데이트 중단
- `docker.io/bitnami` → `docker.io/bitnamilegacy`로 이동 (업데이트 없음)
- Chart 25.2.0의 기본 이미지(`26.3.3-debian-12-r0`)는 `docker.io/bitnami`에 없어 pull 실패
- **명시적 태그 지정 필수**: `bitnamilegacy` 레포지토리의 안정 버전 사용

**업그레이드 옵션:**
1. **현재 상태 유지** (권장): 안정적이고 검증된 26.3.2 버전
2. **Bitnami Secure Images**: 유료 구독으로 최신 버전 사용 (26.5.x)
3. **Keycloak Operator**: 공식 이미지(`quay.io/keycloak/keycloak`) 사용

**버전 변경 방법:**
```hcl
# eks-terraform/variables.tf
variable "keycloak_image_tag" {
  description = "Keycloak 이미지 태그"
  type        = string
  default     = "26.3.2-debian-12-r2"  # 여기서 변경
}
```

## 💰 비용 최적화

- **S3 Gateway Endpoint**: NAT Gateway 비용 절감 (월 $50-100)
- **Karpenter**: 필요 시에만 노드 생성 (60-70% 절감)
- **Spot 인스턴스**: On-Demand 대비 최대 90% 할인
- **자동 정리**: 미사용 노드 1분 후 제거

## 📚 참고 자료

- [Terraform AWS EKS Module](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws/latest)
- [Karpenter Documentation](https://karpenter.sh/)
- [ArgoCD Documentation](https://argo-cd.readthedocs.io/)
- [AWS EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
