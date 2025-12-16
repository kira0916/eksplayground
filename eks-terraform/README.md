# EKS Terraform 인프라

Terraform으로 관리되는 AWS EKS 클러스터 인프라입니다.

## 📋 사전 요구사항

- Terraform >= 1.0
- AWS CLI 설정 완료
- kubectl 설치

## 🚀 빠른 시작

### 1. 초기화
```powershell
cd eks-terraform
.\scripts\init.ps1
```

### 2. 인프라 생성 (15-20분 소요)
```powershell
.\scripts\apply.ps1
```

### 3. 인프라 삭제
```powershell
.\scripts\destroy.ps1
```

## 📁 파일 구조

```
eks-terraform/
├── main.tf                      # Provider 설정
├── variables.tf                 # 변수 정의
├── outputs.tf                   # 출력 값
├── vpc.tf                       # VPC 리소스
├── eks.tf                       # EKS 클러스터
├── terraform.tfvars.example     # 변수 예시
├── .gitignore                   # Git 제외 파일
└── scripts/                     # 헬퍼 스크립트
    ├── init.ps1
    ├── apply.ps1
    └── destroy.ps1
```

## 🔧 인프라 구성

### VPC
- CIDR: 10.0.0.0/16
- 3개 가용 영역
- 퍼블릭 서브넷 3개
- 프라이빗 서브넷 3개
- Single NAT Gateway

### EKS 클러스터
- Kubernetes 버전: 1.34
- 관리형 노드 그룹
- 노드 타입: t3.medium
- 노드 수: 2 (최소 1, 최대 3)

### 애드온
- CoreDNS
- kube-proxy
- VPC CNI
- EBS CSI Driver
- ExternalDNS (Helm)

## ⚙️ 커스터마이징

`terraform.tfvars` 파일을 수정하여 설정을 변경할 수 있습니다:

```hcl
aws_region         = "ap-northeast-2"
cluster_name       = "my-cluster"
cluster_version    = "1.30"
node_instance_type = "t3.large"
node_desired_size  = 3
```

## 📝 주요 명령어

### Terraform 명령어
```powershell
# 초기화
terraform init

# 계획 확인
terraform plan

# 적용
terraform apply

# 삭제
terraform destroy

# 출력 확인
terraform output

# 상태 확인
terraform show
```

### kubectl 설정
```powershell
# kubeconfig 업데이트
aws eks update-kubeconfig --region ap-northeast-2 --name dev-cluster

# 클러스터 확인
kubectl cluster-info
kubectl get nodes
```

## 🧪 애플리케이션 배포

인프라 생성 후 애플리케이션을 배포할 수 있습니다:

```powershell
kubectl apply -f your-deployment.yaml
```

## 💰 예상 비용

- EKS 클러스터: $0.10/시간
- EC2 인스턴스 (t3.medium x2): ~$0.08/시간
- NAT Gateway: ~$0.045/시간
- ELB (LoadBalancer 사용시): ~$0.025/시간
- **총 예상**: ~$0.25/시간

## 🔒 보안 고려사항

- 클러스터 엔드포인트는 퍼블릭 액세스 허용
- 프로덕션 환경에서는 프라이빗 엔드포인트 사용 권장
- IAM 역할 및 정책 최소 권한 원칙 적용
- 보안 그룹 규칙 검토 필요

## 📊 모니터링

CloudWatch 로그가 활성화되어 있습니다:
- API 서버
- Audit
- Authenticator
- Controller Manager
- Scheduler

## 🔗 참고 자료

- [Terraform AWS EKS Module](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws/latest)
- [Terraform AWS VPC Module](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws/latest)
- [AWS EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
