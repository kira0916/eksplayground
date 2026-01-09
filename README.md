# EKS Playground

AWS 인프라 및 EKS를 Terraform으로 관리하는 프로젝트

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

> 모든 버전은 `eks-terraform/terraform.tfvars`에서 중앙 관리됩니다.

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
- **kube-prometheus-stack**: 65.1.1 (`terraform.tfvars`)
- **ArgoCD**: 5.51.6 (`terraform.tfvars`)
- **AWS Load Balancer Controller**: 1.8.2 (`terraform.tfvars`)
- **Keycloak**: 25.0.0 (App: 26.3.2) (`terraform.tfvars`)
- **Thanos**: 17.3.0 (App: 0.39.2) (`terraform.tfvars`)

### EKS Addons
- **Kubernetes**: 1.34 (`terraform.tfvars`)
- **CoreDNS**: v1.12.4-eksbuild.1 (`terraform.tfvars`)
- **kube-proxy**: v1.34.1-eksbuild.2 (`terraform.tfvars`)
- **VPC CNI**: v1.21.0-eksbuild.4 (`terraform.tfvars`)
- **EBS CSI Driver**: v1.53.0-eksbuild.1 (`terraform.tfvars`)
- **Pod Identity Agent**: v1.3.10-eksbuild.1 (`terraform.tfvars`)
- **ExternalDNS**: v0.20.0-eksbuild.1 (`terraform.tfvars`)

## 📊 Thanos 장기 메트릭 저장

### 아키텍처
Prometheus의 메트릭을 S3에 장기 보관하고 Thanos를 통해 통합 조회합니다.

```
Prometheus → Thanos Sidecar → S3 (장기 저장)
                ↓
         Thanos Query ← Thanos Store Gateway (S3 읽기)
                ↓
           Thanos UI
```

### 주요 컴포넌트

**1. Thanos Sidecar**
- Prometheus Pod에 사이드카로 배포
- 실시간 메트릭을 Thanos Query에 제공
- 2시간마다 메트릭 블록을 S3에 업로드

**2. Thanos Store Gateway**
- S3에 저장된 과거 메트릭 블록 읽기
- 메모리 캐싱으로 빠른 조회
- Thanos Query에 과거 데이터 제공

**3. Thanos Query**
- Sidecar와 Store Gateway를 통합 조회
- PromQL 쿼리 지원
- 실시간 + 과거 데이터 통합 뷰

**4. Thanos Compactor**
- S3 블록 압축 및 다운샘플링
- 보존 정책 적용 (30일/90일/365일)
- 스토리지 비용 최적화

### 데이터 보존 정책
- **Raw 데이터**: 30일 (5분 해상도)
- **5분 다운샘플**: 90일
- **1시간 다운샘플**: 365일

### S3 수명 주기
- **90일 후**: Glacier로 이동
- **365일 후**: 자동 삭제

### IAM 권한
- **EKS Pod Identity** 사용
- Prometheus와 Thanos 컴포넌트가 S3 접근
- 최소 권한 원칙 적용 (ListBucket, GetObject, PutObject)

### 접속 정보
- **Thanos Query UI**: https://thanos.heeyun.net
- **S3 버킷**: `dev-cluster-thanos-metrics`

### 사용 방법
1. Thanos UI 접속
2. Graph 탭에서 PromQL 쿼리 입력
3. 시간 범위를 과거로 설정하여 S3 데이터 조회
4. Store Filter에서 데이터 소스 선택 가능

## 다음 작업: Fluent Bit + OpenSearch 로그 수집

### 작업 순서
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

### 예상 리소스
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

## � 프리소스 사용량

### 노드 구성
- **인스턴스 타입**: t3.medium (2 vCPU, 4GB RAM)
- **노드 수**: 3개
- **총 리소스**: 6 vCPU, 12GB RAM

### 주요 Pod 리소스 요청/제한

| 네임스페이스       | Pod                       | CPU 요청 | 메모리 요청   | CPU 제한  |  메모리 제한 |
|------------------|---------------------------|----------|-------------|----------|-------------|
| **monitoring**   | Prometheus                | 500m     | 1Gi         | 1        | 2Gi         |
| **monitoring**   | Grafana                   | 200m     | 256Mi       | 500m     | 512Mi       |
| **monitoring**   | AlertManager              | 100m     | 128Mi       | 200m     | 256Mi       |
| **monitoring**   | Thanos Query              | 200m     | 256Mi       | 500m     | 512Mi       |
| **monitoring**   | Thanos Store Gateway      | 200m     | 512Mi       | 500m     | 1Gi         |
| **monitoring**   | Thanos Compactor          | 200m     | 512Mi       | 500m     | 1Gi         |
| **keycloak**     | Keycloak                  | 500m     | 512Mi       | 1        | 1Gi         |
| **keycloak**     | PostgreSQL                | 250m     | 256Mi       | 500m     | 512Mi       |
| **argocd**       | Application Controller    | 250m     | 256Mi       | 500m     | 512Mi       |
| **argocd**       | Repo Server               | 100m     | 128Mi       | 200m     | 256Mi       |
| **argocd**       | Server                    | 100m     | 128Mi       | 200m     | 256Mi       |
| **kube-system**  | AWS LB Controller         | 100m     | 200Mi       | 200m     | 500Mi       |
| **external-dns** | ExternalDNS               | 10m      | 32Mi        | -        | 64Mi        |
|------------------|---------------------------|----------|-------------|----------|-------------|

### 리소스 요약
- **총 CPU 요청**: ~3.5 vCPU (노드당 약 1.2 vCPU)
- **총 메모리 요청**: ~4.5GB (노드당 약 1.5GB)
- **주요 리소스 소비자**:
  1. Prometheus (500m CPU, 1Gi Memory)
  2. Keycloak (500m CPU, 512Mi Memory)
  3. PostgreSQL (250m CPU, 256Mi Memory)
  4. ArgoCD Application Controller (250m CPU, 256Mi Memory)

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
│   │   └── kube-prometheus-stack-values.yaml         # 모니터링 스택 설정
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
│   ├── acm.tf                             # SSL 인증서 관리 (ACM)
│   ├── argocd.tf                          # ArgoCD GitOps 도구 (Helm)
│   ├── prometheus.tf                      # 모니터링 스택 (Helm)
│   └── keycloak.tf                        # Keycloak IAM/SSO (Helm)
│
└── k8s-manifests/                        # Kubernetes 매니페스트 파일들
    ├── external-dns-config.yaml          # ExternalDNS 설정
    └── test-external-dns.yaml            # DNS 테스트용 매니페스트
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