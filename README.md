# EKS Playground

AWS 인프라 및 EKS를 Terraform으로 관리하는 프로젝트

## 현재 작업 내용

### Keycloak 설치 실패
**상태**: 미해결  
**문제**: Helm 차트 다운로드 실패 - `invalid_reference: invalid tag`  
**원인**: Bitnami Keycloak Helm 차트 버전 지정 문제. 버전을 명시하지 않아도 동일한 오류 발생  
**영향**: Keycloak 배포 불가, PostgreSQL Pod는 정상 실행 중  
**다음 단계**: 
- Helm 차트 repository 캐시 문제 확인 필요
- 다른 Keycloak Helm 차트 (codecentric 등) 고려
- 또는 직접 Kubernetes 매니페스트로 배포 검토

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
│   └── prometheus.tf                      # 모니터링 스택 (Helm)
│
└── k8s-manifests/                        # Kubernetes 매니페스트 파일들
    ├── external-dns-config.yaml          # ExternalDNS 설정
    ├── kubernetes-dashboard.yaml         # Kubernetes Dashboard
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