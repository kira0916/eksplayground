# NGINX Ingress → Istio 마이그레이션 가이드

## 📋 개요

NGINX Ingress Controller에서 Istio Service Mesh로 마이그레이션하는 방법입니다.

## 🔄 주요 차이점

| 항목 | NGINX Ingress | Istio |
|------|--------------|-------|
| **타입** | Ingress Controller | Service Mesh |
| **복잡도** | 낮음 | 높음 |
| **기능** | L7 라우팅 | 트래픽 관리, 보안, 관찰성 |
| **리소스** | Ingress | Gateway + VirtualService |
| **사이드카** | 없음 | Envoy Proxy 자동 주입 |
| **학습 곡선** | 쉬움 | 어려움 |

## 🚀 마이그레이션 단계

### 1. NGINX Ingress 제거

```bash
# Terraform에서 제거
cd eks-terraform
terraform destroy -target=helm_release.nginx_ingress

# 또는 파일 이름 변경
mv nginx-ingress.tf nginx-ingress.tf.disabled
```

### 2. Istio 설치

```bash
# istio.tf.example → istio.tf로 이름 변경
mv istio.tf.example istio.tf

# Terraform 적용
terraform init
terraform plan
terraform apply
```

### 3. 애플리케이션 매니페스트 변경

**기존 (NGINX Ingress):**
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: nginx-ingress
spec:
  ingressClassName: nginx
  rules:
  - http:
      paths:
      - path: /
        backend:
          service:
            name: nginx-service
```

**변경 후 (Istio):**
```yaml
apiVersion: networking.istio.io/v1beta1
kind: Gateway
metadata:
  name: nginx-gateway
spec:
  selector:
    istio: ingress
  servers:
  - port:
      number: 80
      protocol: HTTP
    hosts:
    - "*"
---
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: nginx-vs
spec:
  hosts:
  - "*"
  gateways:
  - nginx-gateway
  http:
  - route:
    - destination:
        host: nginx-service
```

### 4. 네임스페이스에 Sidecar 주입 활성화

```bash
# default 네임스페이스에 자동 주입 활성화
kubectl label namespace default istio-injection=enabled

# 기존 파드 재시작 (Sidecar 주입)
kubectl rollout restart deployment nginx
```

### 5. 확인

```bash
# Istio 컴포넌트 확인
kubectl get pods -n istio-system
kubectl get pods -n istio-ingress

# Gateway 확인
kubectl get gateway
kubectl get virtualservice

# Sidecar 주입 확인 (2/2 = 앱 + Envoy)
kubectl get pods
# NAME                     READY   STATUS
# nginx-xxx                2/2     Running
```

## 📊 비교

### NGINX Ingress 구조
```
인터넷
  ↓
AWS NLB
  ↓
NGINX Ingress Controller
  ↓
Service
  ↓
Pod
```

### Istio 구조
```
인터넷
  ↓
AWS NLB
  ↓
Istio Ingress Gateway
  ↓
VirtualService (라우팅 규칙)
  ↓
Service
  ↓
Pod (+ Envoy Sidecar)
```

## 💡 Istio 추가 기능

### 1. 트래픽 분할 (Canary Deployment)
```yaml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: nginx-vs
spec:
  http:
  - route:
    - destination:
        host: nginx-v1
      weight: 90
    - destination:
        host: nginx-v2
      weight: 10  # 10%만 새 버전으로
```

### 2. 재시도 및 타임아웃
```yaml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: nginx-vs
spec:
  http:
  - route:
    - destination:
        host: nginx-service
    retries:
      attempts: 3
      perTryTimeout: 2s
    timeout: 10s
```

### 3. mTLS (상호 TLS)
```yaml
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
spec:
  mtls:
    mode: STRICT  # 모든 통신 암호화
```

## ⚠️ 주의사항

1. **리소스 증가**: 각 파드에 Envoy Sidecar 추가 (메모리 ~50MB)
2. **복잡도**: 학습 곡선이 높음
3. **디버깅**: 문제 해결이 더 어려움
4. **비용**: 리소스 사용량 증가

## 🎯 언제 Istio를 사용할까?

**Istio 사용 권장:**
- ✅ 마이크로서비스 아키텍처
- ✅ 서비스 간 보안 통신 필요
- ✅ 고급 트래픽 관리 (Canary, A/B 테스트)
- ✅ 분산 추적 및 관찰성 필요

**NGINX Ingress 사용 권장:**
- ✅ 단순한 웹 애플리케이션
- ✅ 빠른 시작 필요
- ✅ 리소스 제약
- ✅ 팀의 Kubernetes 경험 부족

## 📚 참고 자료

- [Istio 공식 문서](https://istio.io/latest/docs/)
- [Istio vs NGINX Ingress](https://istio.io/latest/docs/tasks/traffic-management/ingress/)
- [Istio 설치 가이드](https://istio.io/latest/docs/setup/install/helm/)
