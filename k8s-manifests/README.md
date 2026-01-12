# Kubernetes Manifests

Terraform/Helm으로 관리하지 않는 Kubernetes 리소스 배치합니다.

## 주요 용도

### 1. 개발/테스트용 애플리케이션
- 간단한 테스트 앱
- 디버깅용 Pod
- 임시 작업용 리소스

### 2. 클러스터 설정
- NetworkPolicy
- PodSecurityPolicy
- ResourceQuota
- LimitRange

### 3. 운영 도구
- CronJob (백업, 정리 작업)
- 모니터링 에이전트
- 로그 수집기 설정

### 4. 애플리케이션 배포
- 마이크로서비스 Deployment
- ConfigMap / Secret
- Service / Ingress

## 배포 방법

```bash
# 단일 파일 배포
kubectl apply -f k8s-manifests/example-app.yaml

# 디렉토리 전체 배포
kubectl apply -f k8s-manifests/

# 특정 네임스페이스에 배포
kubectl apply -f k8s-manifests/example-app.yaml -n my-namespace
```

## 파일 구조 예시

```
k8s-manifests/
├── README.md                    # 이 파일
├── example-app.yaml             # 예시 애플리케이션
├── network-policies/            # 네트워크 정책
│   └── deny-all.yaml
├── resource-quotas/             # 리소스 할당량
│   └── dev-quota.yaml
└── cronjobs/                    # 정기 작업
    └── cleanup-job.yaml
```
