# EKS Playground

## 🏗️ 아키텍처

![EKS Playground Architecture](EKS_Infra.png)

전체 인프라 아키텍처는 위 다이어그램을 참고하세요. VPC, EKS 클러스터, 모니터링 스택, GitOps, IAM/SSO, 비용 분석 도구가 포함되어 있습니다.

## 🐳 개발 환경

Dev Container를 사용하여 Terraform, kubectl, Helm, AWS CLI가 포함된 일관된 환경에서 작업합니다.

- **VS Code**: Dev Container 확장으로 자동 연결
- **Kiro**: `docker exec -it <container-id> bash`

### 초기 설정
컨테이너 접속 후 EKS 클러스터 인증 정보 설정:
```bash
aws eks update-kubeconfig --region <region> --name <cluster-name>
```

## 📦 버전 정보

> 모든 버전은 `eks-terraform/terraform.tfvars`에서 관리됩니다.

### Terraform & Providers
- **Terraform**: >= 1.0 (`main.tf`)
- **AWS Provider**: ~> 5.0 (`main.tf`)
- **Kubernetes Provider**: ~> 2.23 (`main.tf`)
- **Helm Provider**: ~> 2.17 (`main.tf`)

### Terraform Modules
- **EKS Module**: ~> 20.0 (`eks.tf`)
- **VPC Module**: ~> 5.0 (`vpc.tf`)
- **IAM Module**: ~> 5.0 (`addons.tf`)

### Helm Charts
- **kube-prometheus-stack**: 77.10.0 (`terraform.tfvars`) ✅ 최신
- **ArgoCD**: 8.5.7 (`terraform.tfvars`) ✅ 최신
- **AWS Load Balancer Controller**: 1.17.0 (App: v2.17.0) (`terraform.tfvars`) ✅ 최신
- **Keycloak**: 25.0.0 (App: 26.3.2) (`terraform.tfvars`)
- **Thanos**: 17.3.1 (App: v0.40.1) (`terraform.tfvars`) ✅ 최신
- **Kubecost**: 2.8.0 (App: 2.8.0) (`terraform.tfvars`) ✅ 최신

### EKS Addons
- **Kubernetes**: 1.34 (`terraform.tfvars`)
- **CoreDNS**: v1.12.4-eksbuild.1 (`terraform.tfvars`)
- **kube-proxy**: v1.34.1-eksbuild.2 (`terraform.tfvars`)
- **VPC CNI**: v1.21.0-eksbuild.4 (`terraform.tfvars`)
- **EBS CSI Driver**: v1.53.0-eksbuild.1 (`terraform.tfvars`)
- **Pod Identity Agent**: v1.3.10-eksbuild.1 (`terraform.tfvars`)
- **ExternalDNS**: v0.20.0-eksbuild.1 (`terraform.tfvars`)

## 📋 다음 작업

### 0. ✅ Karpenter 자동 스케일링 배포 (2026-01-23)

> Fargate 기반 Karpenter로 워크로드에 따른 자동 노드 프로비저닝

#### 주요 기능

**자동 노드 프로비저닝**:
- Pod 스케줄링 실패 시 자동으로 노드 생성
- 미사용 노드 자동 제거 (Consolidation)
- On-Demand 및 Spot 인스턴스 지원

**비용 최적화**:
- 필요한 만큼만 노드 생성 (Pay-as-you-go)
- Spot 인스턴스 활용으로 최대 90% 비용 절감
- 빈 노드 자동 제거 (1분 후)

**고가용성**:
- 다중 AZ 지원 (ap-northeast-2a/b/c)
- PVC Zone Affinity 자동 처리
- 노드 장애 시 자동 복구

#### 구현 내용

**Karpenter 설치** (`karpenter.tf`):
- 버전: 1.8.5 (최신 안정 버전)
- 인증: IRSA (IAM Roles for Service Accounts)
- 실행 환경: Fargate (관리형 노드 불필요)
- DNS 정책: Default (Fargate 호환)
- Replicas: 1 (테스트 환경)

**⚠️ 중요: Pod Identity vs IRSA**:
- Pod Identity는 Fargate에서 지원하지 않음
- Karpenter 모듈이 생성한 IAM Policy를 가져와서 별도 IRSA 생성
- 순서: Karpenter 모듈 → Policy 생성 → Data Source로 Policy 조회 → IRSA 모듈에 Policy 연결
- IRSA Role ARN을 Helm values의 `serviceAccount.annotations`에 주입

**NodePool 설정** (`k8s-manifests/karpenter/nodepool.yaml`):
- 인스턴스 타입: t3.medium (모든 AZ 지원)
- 용량 타입: On-Demand, Spot
- 리소스 제한: CPU 1000, Memory 1000Gi
- Consolidation: 1분 후 빈 노드 제거

**EC2NodeClass 설정** (`k8s-manifests/karpenter/ec2nodeclass.yaml`):
- AMI: AL2023 (Amazon Linux 2023)
- 서브넷/보안그룹: `karpenter.sh/discovery` 태그로 자동 선택
- 볼륨: 20Gi gp3 암호화

**태그 설정**:
- Private Subnets: `karpenter.sh/discovery=dev-cluster` (`vpc.tf`)
- Node Security Group: `karpenter.sh/discovery=dev-cluster` (`eks.tf`)

#### 작동 방식

1. **Pod 스케줄링 실패 감지**
   ```
   Pod → Pending (리소스 부족) → Karpenter 감지
   ```

2. **노드 프로비저닝**
   ```
   Karpenter → EC2 API → t3.medium 생성 (30-60초)
   ```

3. **Pod 스케줄링**
   ```
   새 노드 Ready → Pod 스케줄링 → Running
   ```

4. **자동 정리**
   ```
   노드 비어있음 (1분) → Karpenter → 노드 종료
   ```

#### 인스턴스 타입 선택

**t3.medium 선택 이유**:
- ✅ 모든 AZ 지원 (ap-northeast-2a/b/c)
- ✅ PVC Zone Affinity 문제 해결
- ✅ 적절한 리소스 (2 vCPU, 4GB RAM)
- ✅ 버스트 가능 (CPU 크레딧)

**t3a.medium 제외 이유**:
- ❌ ap-northeast-2b 미지원
- ❌ PVC가 2b에 있는 경우 스케줄링 실패

#### 비용 비교

**기존 (EKS Managed Node Group)**:
- 4x t3.medium 상시 실행
- 월 비용: ~$120 (24시간 x 30일)
- 리소스 낭비: 야간/주말 미사용

**Karpenter 도입 후**:
- 필요 시에만 노드 생성
- Spot 인스턴스 활용 (70% 할인)
- 예상 월 비용: ~$40-60 (60-70% 절감)

#### 모니터링

**NodeClaim 확인**:
```bash
# Karpenter가 생성한 노드 확인
kubectl get nodeclaim

# 노드 상세 정보
kubectl describe nodeclaim <name>
```

**노드 확인**:
```bash
# Karpenter 노드 목록
kubectl get nodes -l karpenter.sh/nodepool=default

# 노드 리소스 사용량
kubectl top nodes
```

**Karpenter 로그**:
```bash
# 프로비저닝 로그 확인
kubectl logs -n karpenter -l app.kubernetes.io/name=karpenter --tail=50

# 실시간 로그
kubectl logs -n karpenter -l app.kubernetes.io/name=karpenter -f
```

#### 주의사항

**PVC Zone Affinity**:
- ⚠️ PVC는 특정 AZ에 고정됨
- ⚠️ 해당 AZ에서 사용 가능한 인스턴스 타입 필요
- ✅ t3.medium은 모든 AZ 지원

**Spot 인스턴스**:
- ⚠️ 2분 전 종료 알림 (Interruption)
- ⚠️ Stateful 워크로드는 On-Demand 권장
- ✅ Karpenter가 자동으로 재스케줄링

**Consolidation**:
- ⚠️ 노드 통합 시 Pod 재스케줄링
- ⚠️ PodDisruptionBudget 설정 권장
- ✅ 1분 대기 후 안전하게 제거

**CoreDNS**:
- ⚠️ Fargate에서 실행 (Karpenter 노드 아님)
- ⚠️ `dnsPolicy: Default` 필수
- ✅ Replicas: 1 (테스트 환경)

#### 파일 구조

```
eks-terraform/
├── karpenter.tf                         # Karpenter Helm 배포
├── eks.tf                               # node_security_group_tags 추가
├── vpc.tf                               # private_subnet_tags 추가
└── terraform.tfvars                     # 버전: 1.8.5

k8s-manifests/karpenter/
├── ec2nodeclass.yaml                    # EC2NodeClass 정의
└── nodepool.yaml                        # NodePool 정의
```

#### 다음 단계

**Spot 인스턴스 최적화**:
- Spot Interruption Handler 설정
- 다양한 인스턴스 타입 추가 (t3.small, t3.large)
- Spot 가격 모니터링

**리소스 최적화**:
- NodePool별 워크로드 분리 (Stateful/Stateless)
- 인스턴스 타입별 비용 분석
- Consolidation 정책 튜닝

**모니터링 강화**:
- Karpenter 메트릭 Prometheus 수집
- Grafana 대시보드 생성
- 비용 추적 (Kubecost 연동)

---

### 1. ✅ 비용 최적화 및 스케줄링 개선 (2026-01-15)

> VPC Gateway Endpoint와 Pod Priority를 통한 비용 절감 및 안정성 향상

#### VPC Gateway Endpoint for S3

**목적**: NAT Gateway 비용 절감 및 성능 향상

**구현 내용**:
- S3 Gateway Endpoint 생성 (`vpc-endpoints.tf`)
- Private/Public Route Table에 자동 라우팅 추가
- 정책 없음 (AWS 기본 Full Access 사용)

**효과**:
- ✅ NAT Gateway 비용 절감: 월 $50-100 예상
- ✅ S3 접근 속도 30-50% 향상 (AWS 내부 네트워크 사용)
- ✅ ECR 이미지 pull 트래픽 무료화
- ✅ Thanos 메트릭 저장 트래픽 무료화

**동작 방식**:
```
기존: Pod → NAT Gateway → Internet → S3 (비용 발생)
현재: Pod → Gateway Endpoint → S3 (무료, 빠름)
```

**적용 대상**:
- ECR 이미지 레이어 다운로드
- Thanos 메트릭 저장소 (S3)
- 기타 모든 S3 접근

#### Pod Priority Classes

**목적**: Stateful 워크로드 우선 스케줄링 및 안정성 보장

**구현 내용** (`priority-classes.tf`):
- `high-priority-stateful` (1000000): PostgreSQL, Prometheus
- `medium-priority` (500000): 중요한 Stateless 애플리케이션
- `low-priority` (100000): 일반 애플리케이션 (기본값)

**효과**:
- ✅ 노드 스케일 업 시 PVC가 있는 Pod 먼저 스케줄링
- ✅ 리소스 부족 시 낮은 Priority Pod Evict하고 중요한 Pod 스케줄링
- ✅ Zone Affinity 제약이 있는 Stateful Pod의 안정성 향상

**적용 대상**:
- PostgreSQL: `high-priority-stateful` (PVC 있음)
- Prometheus: `high-priority-stateful` (PVC 있음)
- 기타 Pod: `low-priority` (기본값)

**스케줄링 순서**:
```
1. high-priority-stateful (1000000)
   - PostgreSQL, Prometheus
2. medium-priority (500000)
   - 중요한 Stateless 애플리케이션
3. low-priority (100000)
   - ArgoCD, Grafana, Thanos Query 등
```

#### 주의사항

**VPC Gateway Endpoint**:
- ⚠️ S3만 지원 (DynamoDB Gateway Endpoint는 제거됨)
- ⚠️ 정책 없음 = IAM Role로 실제 권한 제어
- ⚠️ ECR 이미지 pull 실패 시 Gateway Endpoint 정책 확인

**Pod Priority**:
- ⚠️ Preemption 발생 가능 (낮은 Priority Pod 강제 종료)
- ⚠️ PodDisruptionBudget과 함께 사용 권장
- ⚠️ EBS PVC Zone Affinity는 Priority로 해결 불가 (각 Zone에 충분한 노드 필요)

---

### 2. ✅ 버전 업데이트 완료 (2026-01-13)

> 주요 컴포넌트를 최신 버전으로 업데이트 완료

#### 업데이트 완료 항목

| 항목 | 이전 버전 | 현재 버전 | 상태 |
|------|----------|----------|------|
| **kube-prometheus-stack** | 65.1.1 | 77.10.0 | ✅ 완료 |
| **ArgoCD** | 5.51.6 | 8.5.7 | ✅ 완료 |
| **AWS Load Balancer Controller** | 1.8.2 | 1.17.0 (v2.17.0) | ✅ 완료 |
| **Thanos** | 17.3.0 (v0.36.1) | 17.3.1 (v0.40.1) | ✅ 완료 |

#### 주요 변경사항

**kube-prometheus-stack (65.1.1 → 77.10.0)**
- Prometheus Operator 업데이트
- Grafana 최신 버전 포함
- 새로운 대시보드 및 알림 규칙 추가

**ArgoCD (5.51.6 → 8.5.7)**
- Redis 보안 강화 (자동 비밀번호 생성)
- `argocd-redis-secret-init` Job 추가
- UI 및 성능 개선

**AWS Load Balancer Controller (1.8.2 → 1.17.0)**
- IAM 권한 추가: `DescribeListenerAttributes`
- 새로운 CRD 추가: `albtargetcontrolconfigs`, `globalaccelerators`
- Gateway API 지원 개선

**Thanos (17.3.0 → 17.3.1, v0.36.1 → v0.40.1)**
- 성능 개선 및 버그 수정
- 쿼리 최적화

#### 남은 업데이트 대상

| 항목 | 현재 버전 | 최신 버전 | 파일 위치 | 비고 |
|------|----------|----------|----------|------|
| **Terraform EKS Module** | ~> 20.0 | ~> 21.0 | `eks.tf` | 메이저 업데이트 (AWS Provider 6.0 지원) |
| **Terraform VPC Module** | ~> 5.0 | ~> 6.0 | `vpc.tf` | 메이저 업데이트 |

#### 업데이트 순서

1. **사전 준비**
   ```bash
   # 현재 상태 백업
   terraform state pull > terraform.tfstate.backup
   
   # 각 모듈/차트의 CHANGELOG 확인
   # - EKS Module: https://github.com/terraform-aws-modules/terraform-aws-eks/blob/master/CHANGELOG.md
   # - VPC Module: https://github.com/terraform-aws-modules/terraform-aws-vpc/releases
   # - ArgoCD: https://github.com/argoproj/argo-helm/releases
   # - AWS LB Controller: https://github.com/kubernetes-sigs/aws-load-balancer-controller/releases
   ```

2. **Terraform Modules 업데이트**
   - `eks.tf`: `version = "~> 21.0"` 변경
   - `vpc.tf`: `version = "~> 6.0"` 변경
   - Breaking changes 확인 및 코드 수정
   - `terraform init -upgrade`
   - `terraform plan` 검토

3. **Helm Charts 업데이트 (단계별)**
   - **kube-prometheus-stack** (65.1.1 → 77.10.0)
     - `terraform.tfvars`에서 버전 변경
     - values 파일 호환성 확인
     - 테스트 후 적용
   
   - **ArgoCD** (5.51.6 → 8.5.7)
     - 메이저 업데이트로 설정 변경 가능성 높음
     - values 파일 마이그레이션 가이드 확인
     - 기존 애플리케이션 백업
   
   - **AWS Load Balancer Controller** (1.8.2 → 2.17.0)
     - CRD 업데이트 필수: `kubectl apply -f <new-crd-url>`
     - Gateway API 지원 추가됨
     - 기존 Ingress 리소스 호환성 확인

4. **검증 및 테스트**
   ```bash
   # 각 서비스 상태 확인
   kubectl get pods -A
   kubectl get ingress -A
   
   # 서비스 접속 테스트
   curl https://argocd.heeyun.net
   curl https://grafana.heeyun.net
   curl https://prometheus.heeyun.net
   ```

5. **롤백 계획**
   - Terraform state 백업 보관
   - 각 차트별 이전 버전 values 파일 보관
   - 문제 발생 시 `terraform apply` 이전 상태로 복구

#### 주의사항
- ⚠️ **프로덕션 환경**: 개발 환경에서 먼저 테스트 후 적용
- ⚠️ **다운타임**: ArgoCD, Prometheus 업데이트 시 일시적 중단 가능
- ⚠️ **데이터 손실**: Prometheus 데이터는 Thanos에 백업되어 있으나, 업데이트 전 확인 권장

---

### 4. ✅ Kubecost 비용 분석 도구 배포 (2026-01-19)

> Kubernetes 클러스터의 리소스 비용을 실시간으로 분석하고 최적화 제안을 제공하는 도구

#### 주요 기능

**비용 가시성**:
- Namespace, Deployment, Pod별 실시간 비용 분석
- CPU, 메모리, 스토리지, 네트워크 비용 분리
- 시간대별 비용 추이 분석

**최적화 제안**:
- 과다 프로비저닝된 리소스 식별
- 미사용 리소스 탐지
- 적정 리소스 요청/제한 권장

**멀티 클러스터 지원**:
- 여러 클러스터의 비용 통합 분석
- 클러스터 간 비용 비교

#### 구현 내용

**Helm 배포** (`kubecost.tf`):
- Chart 버전: 2.8.0 (최신 안정 버전)
- 기존 Prometheus 연동 (중복 설치 방지)
- 10Gi PVC로 비용 데이터 저장

**우선순위 설정**:
- `high-priority-stateful` 적용
- PVC 사용으로 특정 가용영역(ap-northeast-2a)에 고정
- 노드 리소스 부족 시 낮은 우선순위 Pod evict 가능

**Ingress 설정**:
- 기존 ALB 공유 (`eks-services` 그룹)
- HTTPS 자동 리다이렉트
- ExternalDNS로 Route53 자동 등록

**리소스 할당**:
- Cost Analyzer: 200m CPU, 512Mi Memory (제한: 800m CPU, 1Gi Memory)
- Forecasting: 100m CPU, 128Mi Memory (제한: 200m CPU, 256Mi Memory)


### 주요 대시보드

**Overview**:
- 클러스터 전체 월간 비용
- 비용 추이 그래프
- 상위 비용 소비 Namespace

**Allocations**:
- Namespace, Deployment, Pod별 상세 비용
- CPU, 메모리, 스토리지, 네트워크 비용 분리
- 커스텀 필터링 및 그룹화

**Savings**:
- 과다 프로비저닝된 리소스 식별
- 미사용 PVC 탐지
- 예상 절감 금액 계산

#### 비용 최적화 팁

**리소스 요청 최적화**:
```bash
# Kubecost 권장사항 확인
# Savings > Right-sizing recommendations

# 예시: Prometheus 리소스 조정
# 현재: requests 500m CPU, 1Gi Memory
# 실제 사용: 300m CPU, 600Mi Memory
# 권장: requests 350m CPU, 700Mi Memory
```

**미사용 리소스 정리**:
```bash
# 미사용 PVC 확인
kubectl get pvc -A

# 오래된 PVC 삭제
kubectl delete pvc <pvc-name> -n <namespace>
```

**노드 타입 최적화**:
- Kubecost가 워크로드 패턴 분석
- 적절한 인스턴스 타입 권장
- Spot 인스턴스 사용 가능 여부 제안

#### 주의사항

- ⚠️ **초기화 시간**: 첫 배포 후 15-25분 대기 필요
- ⚠️ **PVC 의존성**: ap-northeast-2a 가용영역에 고정됨
- ⚠️ **Prometheus 연동**: 기존 Prometheus 메트릭 필요
- ⚠️ **비용 정확도**: AWS 실제 청구서와 5-10% 오차 가능

#### 파일 구조

```
eks-terraform/
├── kubecost.tf                          # Kubecost Helm 배포
├── helm-values/
│   └── kubecost-values.yaml             # Kubecost 설정
├── variables.tf                         # kubecost_chart_version 변수
└── terraform.tfvars                     # 버전: 2.8.0
```

---

### 3. Fluent Bit + OpenSearch 로그 수집

#### 작업 순서
1. **AWS OpenSearch Service 생성 (Terraform)**
   - VPC 내부 배포 (Private Subnet)
   - 보안 그룹 설정 (EKS 노드에서만 접근 가능)
   - 도메인 엔드포인트 및 OpenSearch Dashboards 엔드포인트 생성
   - Fine-grained access control 설정

2. **Fluent Bit 배포 (Helm)**
   - DaemonSet으로 모든 노드에 배포
   - 컨테이너 로그 수집 (/var/log/containers/*)
   - OpenSearch 출력 플러그인 설정
   - IAM Role for Service Account (IRSA) 구성

3. **OpenSearch 인덱스 및 대시보드 설정**
   - 인덱스 패턴 생성 (fluent-bit-*)
   - OpenSearch Dashboards에서 시각화 구성
   - 로그 보존 정책 설정 (Index State Management)

4. **테스트 및 검증**
   - 샘플 로그 생성 및 확인
   - OpenSearch Dashboards에서 로그 조회
   - 필터링 및 검색 테스트

#### 예상 리소스
- `eks-terraform/opensearch.tf` - OpenSearch 도메인 생성
- `eks-terraform/fluent-bit.tf` - Fluent Bit Helm 배포
- `eks-terraform/helm-values/fluent-bit-values.yaml` - Fluent Bit 설정

## 🚀 배포된 서비스

| 서비스 | URL | 설명 |
|--------|-----|------|
| ArgoCD | https://argocd.heeyun.net | GitOps 배포 도구 |
| Grafana | https://grafana.heeyun.net | 모니터링 대시보드 |
| Prometheus | https://prometheus.heeyun.net | 메트릭 수집 (OIDC 인증) |
| AlertManager | https://alertmanager.heeyun.net | 알림 관리 |
| **Thanos** | https://thanos.heeyun.net | 장기 메트릭 저장/조회 |
| **Keycloak** | https://keycloak.heeyun.net | IAM/SSO 솔루션 |
| **Kubecost** | https://kubecost.heeyun.net | 클러스터 비용 분석 |
| **Simple Webpage** | https://demo.heeyun.net | ArgoCD 배포 데모 |

## � 프리소스 사용량

### 노드 구성
- **Karpenter 자동 스케일링**: 워크로드에 따라 자동으로 노드 생성/제거
- **인스턴스 타입**: t3.medium (2 vCPU, 4GB RAM)
- **용량 타입**: On-Demand, Spot
- **Fargate**: Karpenter, CoreDNS 실행

### 주요 Pod 리소스 요청/제한

| 네임스페이스       | Pod                       | CPU 요청 | 메모리 요청   | CPU 제한  |  메모리 제한 |
|------------------|---------------------------|----------|-------------|----------|-------------|
| **monitoring**   | Prometheus                | 500m     | 1Gi         | 1        | 2Gi         |
| **monitoring**   | Grafana                   | 200m     | 256Mi       | 500m     | 512Mi       |
| **monitoring**   | AlertManager              | 100m     | 128Mi       | 200m     | 256Mi       |
| **monitoring**   | Thanos Query              | 200m     | 256Mi       | 500m     | 512Mi       |
| **monitoring**   | Thanos Store Gateway      | 200m     | 512Mi       | 500m     | 1Gi         |
| **monitoring**   | Thanos Compactor          | 200m     | 512Mi       | 500m     | 1Gi         |
| **kubecost**     | Kubecost Cost Analyzer    | 200m     | 512Mi       | 800m     | 1Gi         |
| **kubecost**     | Kubecost Forecasting      | 100m     | 128Mi       | 200m     | 256Mi       |
| **keycloak**     | Keycloak                  | 500m     | 512Mi       | 1        | 1Gi         |
| **keycloak**     | PostgreSQL                | 250m     | 256Mi       | 500m     | 512Mi       |
| **argocd**       | Application Controller    | 250m     | 256Mi       | 500m     | 512Mi       |
| **argocd**       | Repo Server               | 100m     | 128Mi       | 200m     | 256Mi       |
| **argocd**       | Server                    | 100m     | 128Mi       | 200m     | 256Mi       |
| **kube-system**  | AWS LB Controller         | 100m     | 200Mi       | 200m     | 500Mi       |
| **external-dns** | ExternalDNS               | 10m      | 32Mi        | -        | 64Mi        |
|------------------|---------------------------|----------|-------------|----------|-------------|

### 리소스 요약
- **총 CPU 요청**: ~4 vCPU (노드당 약 0.7 vCPU, 6개 노드)
- **총 메모리 요청**: ~5GB (노드당 약 0.8GB, 6개 노드)
- **주요 리소스 소비자**:
  1. Prometheus (500m CPU, 1Gi Memory)
  2. Keycloak (500m CPU, 512Mi Memory)
  3. PostgreSQL (250m CPU, 256Mi Memory)
  4. ArgoCD Application Controller (250m CPU, 256Mi Memory)
  5. Kubecost Cost Analyzer (200m CPU, 512Mi Memory)

> **참고**: 시스템 Pod (kube-proxy, coredns, aws-node, ebs-csi 등)는 별도로 약 1 vCPU, 1GB RAM 사용

## 📁 프로젝트 구조

```
.
├── backend-setup/                         # Terraform 백엔드 설정 (S3 + DynamoDB)
│   ├── main.tf                            # S3 버킷 및 DynamoDB 테이블 생성
│   ├── outputs.tf                         # 백엔드 정보 출력
│   └── variables.tf                       # 백엔드 설정 변수
│
├── eks-terraform/                        # EKS 클러스터 메인 설정
│   ├── helm-values/                      # Helm 차트 values 파일들
│   │   ├── argocd-values.yaml            # ArgoCD 설정
│   │   ├── aws-load-balancer-controller-values.yaml  # ALB Controller 설정
│   │   ├── keycloak-values.yaml          # Keycloak 설정
│   │   ├── kube-prometheus-stack-values.yaml         # 모니터링 스택 설정
│   │   ├── thanos-values.yaml            # Thanos 설정
│   │   └── kubecost-values.yaml          # Kubecost 비용 분석 설정
│   │
│   ├── main.tf                            # Provider 및 백엔드 설정
│   ├── variables.tf                       # 모든 변수 정의
│   ├── terraform.tfvars                   # 변수 값 설정
│   ├── outputs.tf                         # 출력 값들
│   │
│   ├── vpc.tf                             # VPC, 서브넷, 라우팅 테이블
│   ├── eks.tf                             # EKS 클러스터, 노드 그룹
│   ├── addons.tf                          # EKS Addons (ExternalDNS, EBS CSI Driver)
│   ├── aws-load-balancer-controller.tf    # AWS Load Balancer Controller (Helm)
│   ├── storage-class.tf                   # Kubernetes Storage Classes (gp3)
│   ├── priority-classes.tf               # Pod Priority Classes (Stateful 우선순위)
│   ├── vpc-endpoints.tf                   # VPC Gateway Endpoints (S3)
│   ├── acm.tf                             # SSL 인증서 관리 (ACM)
│   ├── argocd.tf                          # ArgoCD GitOps 도구 (Helm)
│   ├── prometheus.tf                      # 모니터링 스택 (Helm)
│   ├── thanos.tf                          # Thanos 장기 메트릭 저장 (Helm)
│   ├── keycloak.tf                        # Keycloak IAM/SSO (Helm)
│   └── kubecost.tf                        # Kubecost 비용 분석 (Helm)
│
└── k8s-manifests/                        # Kubernetes 매니페스트 파일들
    ├── argocd-apps/                      # ArgoCD Application 정의
    │   └── simple-webpage-app.yaml       # Simple Webpage 앱 배포 설정
    ├── simple-webpage/                   # ArgoCD로 배포되는 웹페이지
    │   ├── namespace.yaml                # 네임스페이스
    │   ├── configmap.yaml                # HTML 컨텐츠
    │   ├── deployment.yaml               # Nginx 배포
    │   ├── service.yaml                  # 서비스
    │   ├── ingress.yaml                  # ALB Ingress (공유 ALB 사용)
    │   └── README.md                     # 배포 가이드
    ├── external-dns-config.yaml          # ExternalDNS 설정
    ├── test-external-dns.yaml            # DNS 테스트용 매니페스트
    └── example-app.yaml                  # 예제 애플리케이션 (참고용)
```

### 파일별 역할

#### 백엔드 설정 (`backend-setup/`) - 테라폼 셋팅 
- **main.tf**: Terraform 상태 파일을 저장할 S3 버킷과 상태 잠금용 DynamoDB 테이블 생성
- **variables.tf**: 백엔드 리소스 이름 및 설정 변수
- **outputs.tf**: 생성된 S3 버킷과 DynamoDB 테이블 정보 출력

#### EKS 인프라 (`eks-terraform/`)

**핵심 설정 파일:**
- **main.tf**: AWS Provider, Terraform 백엔드, Helm/Kubernetes Provider 설정
- **variables.tf**: 모든 리소스에서 사용하는 변수들 정의
- **terraform.tfvars**: 실제 변수 값들 (클러스터 이름, 버전, 도메인 등)
- **outputs.tf**: 클러스터 정보, 인증서 ARN 등 중요한 정보 출력

**인프라 리소스:**
- **vpc.tf**: 3개 AZ에 걸친 VPC, Public/Private 서브넷, NAT Gateway
- **eks.tf**: EKS 클러스터, 관리형 노드 그룹, 기본 addon들

**EKS Addons vs Helm Charts:**
- **addons.tf**: AWS에서 공식 관리하는 EKS Addon들
  - ExternalDNS (Route53 자동 DNS 관리)
  - EBS CSI Driver (영구 볼륨 스토리지)
- **aws-load-balancer-controller.tf**: Helm으로 설치하는 ALB/NLB 컨트롤러
- **argocd.tf**: GitOps 배포 도구 (Helm)
- **prometheus.tf**: 모니터링 스택 - Prometheus, Grafana, AlertManager (Helm)
- **thanos.tf**: 장기 메트릭 저장 - Thanos 컴포넌트, S3 버킷, IAM 권한 (Helm + Terraform)
- **keycloak.tf**: IAM/SSO 솔루션 - Keycloak + PostgreSQL (Helm + Kubernetes)

**기타 설정:**
- **storage-class.tf**: gp3 스토리지 클래스 설정 (기본값으로 설정)
- **acm.tf**: 다중 도메인 SSL 인증서 관리

**Helm Values:**
- **helm-values/**: 각 Helm 차트의 상세 설정을 별도 YAML 파일로 관리
  - 인라인 설정 대신 외부 파일 사용으로 가독성 향상
  - 템플릿 함수로 Terraform 변수 주입

#### Kubernetes 매니페스트 (`k8s-manifests/`)
- **external-dns-config.yaml**: ExternalDNS 네임스페이스 및 설정
- **test-external-dns.yaml**: DNS 자동 등록 테스트용 서비스

## 🔑 Keycloak 배포 시 참조

### 주요 특징
- **Chart 버전**: 25.0.0 (Keycloak App 26.3.2)
- **OCI Registry 사용**: `oci://registry-1.docker.io/bitnamicharts`
- **Production Mode**: 운영 환경 최적화 설정
- **외부 PostgreSQL**: 별도 PostgreSQL Pod 사용
- **HTTPS Ingress**: ALB를 통한 SSL 종료

### 해결한 이슈
1. **Terraform Helm Provider 버그**: Bitnami HTTPS URL 사용 시 `invalid_reference: invalid tag` 오류
   - **해결**: OCI 레지스트리로 변경
2. **이미지 태그 문제**: 존재하지 않는 이미지 태그 참조
   - **해결**: `bitnamilegacy` 이미지 사용 및 `allowInsecureImages: true` 설정
3. **Development Mode 경고**: Hostname 설정 문제
   - **해결**: Production mode + 올바른 hostname 환경 변수 설정

### 접속 정보
- **URL**: https://keycloak.heeyun.net
- **Admin Console**: https://keycloak.heeyun.net/admin/master/console/


## 🔄 ArgoCD GitOps 배포

### Private Git 저장소 연동

ArgoCD가 Private GitHub 저장소에 접근하도록 설정되어 있습니다.

#### 저장소 인증 설정

```bash
# GitHub Personal Access Token 생성
# https://github.com/settings/tokens
# 권한: repo (전체)

# ArgoCD에 저장소 Secret 생성
kubectl create secret generic private-repo \
  --from-literal=type=git \
  --from-literal=url=https://github.com/kira0916/eksplayground.git \
  --from-literal=username=kira0916 \
  --from-literal=password=<GITHUB_TOKEN> \
  --namespace=argocd \
  --dry-run=client -o yaml | kubectl apply -f -

# Secret에 ArgoCD 라벨 추가
kubectl label secret private-repo -n argocd \
  argocd.argoproj.io/secret-type=repository --overwrite
```

#### 저장소 확인

```bash
# ArgoCD에 등록된 저장소 확인
kubectl get secret -n argocd -l argocd.argoproj.io/secret-type=repository

# ArgoCD UI에서 확인
# Settings > Repositories
```

### Simple Webpage 배포 예제

`k8s-manifests/simple-webpage/` 디렉토리에 ArgoCD로 배포되는 간단한 웹페이지 예제가 있습니다.

#### 배포 방법

```bash
# ArgoCD Application 생성
kubectl apply -f k8s-manifests/argocd-apps/simple-webpage-app.yaml

# 배포 상태 확인
kubectl get application -n argocd
kubectl get pods -n simple-webpage
kubectl get ingress -n simple-webpage
```

#### GitOps 워크플로우

1. **코드 수정**: `k8s-manifests/simple-webpage/configmap.yaml`의 HTML 수정
2. **Git 커밋**: `git add . && git commit -m "Update webpage"`
3. **Git 푸시**: `git push origin master`
4. **자동 배포**: ArgoCD가 변경사항을 감지하고 자동 배포 (약 3분 이내)

#### 주요 설정

- **자동 동기화**: Git 변경사항 자동 감지 및 배포
- **자동 복구 (Self-Heal)**: 클러스터에서 수동 변경 시 Git 상태로 복구
- **자동 정리 (Prune)**: Git에서 삭제된 리소스를 클러스터에서도 삭제
- **공유 ALB**: 기존 `eks-services` ALB 그룹 사용

### ArgoCD 주요 기능

- **GitOps**: Git을 단일 진실 공급원(Single Source of Truth)으로 사용
- **자동 동기화**: Git 변경사항을 자동으로 클러스터에 반영
- **롤백**: Git 히스토리를 통한 쉬운 롤백
- **멀티 클러스터**: 여러 Kubernetes 클러스터 관리 가능
- **SSO 통합**: Keycloak과 통합 가능

## 🔐 보안 및 인증

### SSL/TLS 인증서

- **ACM (AWS Certificate Manager)**: 자동 갱신되는 SSL 인증서
- **도메인**: `*.heeyun.net` (와일드카드)
- **자동 검증**: Route53 DNS 검증

### IAM 권한

- **IRSA (IAM Roles for Service Accounts)**: Pod별 세밀한 IAM 권한 제어
  - AWS Load Balancer Controller
  - ExternalDNS
  - EBS CSI Driver
  - Thanos (S3 접근)
  - Prometheus (AWS 리소스 모니터링)

### 네트워크 보안

- **Private Subnets**: 워커 노드는 Private Subnet에 배치
- **NAT Gateway**: 아웃바운드 인터넷 접근
- **Security Groups**: 최소 권한 원칙 적용
- **ALB**: 인터넷 페이싱 로드 밸런서로 HTTPS 종료

### 인증 및 인가

- **Keycloak**: 중앙 집중식 IAM/SSO
- **OIDC**: Prometheus, Grafana 등에서 Keycloak 인증 사용
- **ArgoCD**: 내장 인증 또는 Keycloak SSO 연동 가능

## 📊 모니터링 및 로깅

### 메트릭 수집 (Prometheus Stack)

- **Prometheus**: 메트릭 수집 및 단기 저장 (15일)
- **Thanos**: 장기 메트릭 저장 (S3) 및 글로벌 쿼리
- **Grafana**: 시각화 대시보드
- **AlertManager**: 알림 관리

### 메트릭 보존 정책

- **Prometheus**: 15일 (로컬 스토리지)
- **Thanos**: 무제한 (S3 버킷)
  - Raw 데이터: 30일
  - 5분 다운샘플링: 90일
  - 1시간 다운샘플링: 영구 보관

### 주요 대시보드

- **Kubernetes Cluster Monitoring**: 클러스터 전체 리소스 사용량
- **Node Exporter**: 노드별 상세 메트릭
- **Pod Monitoring**: Pod별 CPU, 메모리, 네트워크
- **Persistent Volumes**: 스토리지 사용량




## 📝 참고 자료

### 공식 문서

- [Terraform AWS EKS Module](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws/latest)
- [AWS Load Balancer Controller](https://kubernetes-sigs.github.io/aws-load-balancer-controller/)
- [ArgoCD Documentation](https://argo-cd.readthedocs.io/)
- [Prometheus Operator](https://prometheus-operator.dev/)
- [Thanos Documentation](https://thanos.io/)
- [Keycloak Documentation](https://www.keycloak.org/documentation)

### 유용한 링크

- [Kubernetes Best Practices](https://kubernetes.io/docs/concepts/configuration/overview/)
- [EKS Best Practices Guide](https://aws.github.io/aws-eks-best-practices/)
- [Helm Chart Hub](https://artifacthub.io/)
