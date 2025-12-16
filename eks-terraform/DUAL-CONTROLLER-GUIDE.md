# NGINX + Istio 동시 사용 가이드

## 🎯 왜 두 개를 함께 사용하나?

### 실무 사용 패턴

```
┌─────────────────────────────────────────┐
│         AWS Network Load Balancer       │
└─────────────────┬───────────────────────┘
                  │
        ┌─────────┴─────────┐
        │                   │
┌───────▼────────┐  ┌──────▼──────────┐
│ NGINX Ingress  │  │ Istio Gateway   │
│  Controller    │  │                 │
└───────┬────────┘  └──────┬──────────┘
        │                   │
┌───────▼────────┐  ┌──────▼──────────┐
│  간단한 웹앱    │  │ 마이크로서비스   │
│  - 블로그       │  │ - API Gateway   │
│  - 관리자 페이지 │  │ - 결제 서비스    │
│  - 정적 사이트   │  │ - 주문 서비스    │
└────────────────┘  └─────────────────┘
```

## 📊 사용 기준

| 서비스 타입 | Controller | 이유 |
|-----------|-----------|------|
| **정적 웹사이트** | NGINX | 간단, 빠름, 리소스 적음 |
| **관리자 페이지** | NGINX | 복잡한 기능 불필요 |
| **블로그/CMS** | NGINX | 단순 라우팅만 필요 |
| **API Gateway** | Istio | 트래픽 분할, 재시도 필요 |
| **마이크로서비스** | Istio | 서비스 간 통신 관리 |
| **Canary 배포** | Istio | 점진적 배포 필요 |
| **mTLS 필요** | Istio | 서비스 간 암호화 |

## 🚀 설정 방법

### 1. Terraform으로 두 개 모두 설치

```bash
cd eks-terraform

# 이미 NGINX는 설치되어 있음
# Istio 추가 설치
terraform plan   # istio.tf 확인
terraform apply
```

### 2. IngressClass 확인

```bash
kubectl get ingressclass

# 출력:
# NAME    CONTROLLER
# nginx   k8s.io/ingress-nginx
# istio   istio.io/ingress-controller
```

### 3. 네임스페이스별 전략

```yaml
# 간단한 앱용 네임스페이스
apiVersion: v1
kind: Namespace
metadata:
  name: simple-apps
  # Istio injection 없음

---
# 마이크로서비스용 네임스페이스
apiVersion: v1
kind: Namespace
metadata:
  name: microservices
  labels:
    istio-injection: enabled  # ← Sidecar 자동 주입
```

## 💡 실제 사용 예시

### 예시 1: 블로그 (NGINX)

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: blog-ingress
spec:
  ingressClassName: nginx  # ← NGINX 사용
  rules:
  - host: blog.example.com
    http:
      paths:
      - path: /
        backend:
          service:
            name: wordpress
```

**장점:**
- ✅ 간단
- ✅ 리소스 적음
- ✅ 빠른 응답

### 예시 2: API 서비스 (Istio)

```yaml
apiVersion: networking.istio.io/v1beta1
kind: Gateway
metadata:
  name: api-gateway
spec:
  selector:
    istio: ingress  # ← Istio 사용
  servers:
  - hosts:
    - api.example.com
---
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: api-vs
spec:
  http:
  - route:
    - destination:
        host: api-v2
      weight: 90
    - destination:
        host: api-v1
      weight: 10  # Canary 배포
    retries:
      attempts: 3
    timeout: 5s
```

**장점:**
- ✅ Canary 배포
- ✅ 자동 재시도
- ✅ 트래픽 분할
- ✅ mTLS

## 🔍 LoadBalancer 분리 옵션

### 옵션 1: 하나의 LoadBalancer 공유 (권장)

```
인터넷
  ↓
AWS NLB (1개)
  ↓
┌─────────────────┐
│ NGINX: 80       │
│ Istio: 8080     │  ← 다른 포트 사용
└─────────────────┘
```

**설정:**
```yaml
# nginx-ingress-values.yaml
controller:
  service:
    type: LoadBalancer
    ports:
      http: 80

# istio-ingress-values.yaml
service:
  type: LoadBalancer
  ports:
    - port: 8080  # 다른 포트
```

### 옵션 2: 별도 LoadBalancer (비용 증가)

```
인터넷
  ↓
┌──────────┬──────────┐
│ NLB-1    │ NLB-2    │
│ (NGINX)  │ (Istio)  │
└──────────┴──────────┘
```

**비용:**
- NLB 2개 = 시간당 $0.05 (월 $36)

## 📋 배포 체크리스트

### NGINX 사용 시
- [ ] `ingressClassName: nginx` 설정
- [ ] 간단한 라우팅만 필요
- [ ] Sidecar 불필요

### Istio 사용 시
- [ ] 네임스페이스에 `istio-injection: enabled` 라벨
- [ ] Gateway + VirtualService 생성
- [ ] 파드에 Sidecar 주입 확인 (2/2 Ready)
- [ ] 고급 트래픽 관리 필요

## 🎯 권장 아키텍처

```yaml
# 프론트엔드 (NGINX)
blog.example.com        → NGINX → WordPress
admin.example.com       → NGINX → Admin Panel
static.example.com      → NGINX → Static Site

# 백엔드 API (Istio)
api.example.com/orders  → Istio → Order Service (v1: 90%, v2: 10%)
api.example.com/payment → Istio → Payment Service (mTLS)
api.example.com/users   → Istio → User Service (retry 3x)
```

## ⚡ 성능 비교

| 항목 | NGINX | Istio |
|------|-------|-------|
| **지연시간** | ~1ms | ~3-5ms (Sidecar) |
| **메모리** | ~50MB | ~100MB (앱 + Sidecar) |
| **CPU** | 낮음 | 중간 |
| **복잡도** | 낮음 | 높음 |

## 🔧 트러블슈팅

### 문제: Ingress가 작동 안 함

```bash
# IngressClass 확인
kubectl get ingress <name> -o yaml | grep ingressClassName

# Controller 확인
kubectl get pods -n ingress-nginx
kubectl get pods -n istio-ingress
```

### 문제: Istio Sidecar 주입 안 됨

```bash
# 네임스페이스 라벨 확인
kubectl get namespace <ns> --show-labels

# 라벨 추가
kubectl label namespace <ns> istio-injection=enabled

# 파드 재시작
kubectl rollout restart deployment <name> -n <ns>
```

## 📚 참고 자료

- [NGINX Ingress 문서](https://kubernetes.github.io/ingress-nginx/)
- [Istio 문서](https://istio.io/latest/docs/)
- [Multi-Ingress 패턴](https://kubernetes.io/docs/concepts/services-networking/ingress-controllers/)
