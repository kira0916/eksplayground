# Simple Webpage - ArgoCD 배포 예제

간단한 웹페이지를 ArgoCD로 배포하는 예제입니다.

## 📋 구성 요소

- **Namespace**: simple-webpage
- **Deployment**: Nginx 기반 웹 서버 (2 replicas)
- **Service**: ClusterIP 타입
- **Ingress**: AWS ALB를 통한 외부 노출
- **ConfigMap**: HTML 컨텐츠

## 🚀 배포 방법

### 방법 1: ArgoCD UI를 통한 배포 (권장)

1. ArgoCD UI 접속
   ```bash
   echo "https://argocd.heeyun.net"
   ```

2. 로그인 후 "NEW APP" 클릭

3. 다음 정보 입력:
   - **Application Name**: simple-webpage
   - **Project**: default
   - **Sync Policy**: Automatic
   - **Repository URL**: 이 Git 저장소 URL
   - **Revision**: main (또는 master)
   - **Path**: k8s-manifests/simple-webpage
   - **Cluster URL**: https://kubernetes.default.svc
   - **Namespace**: simple-webpage

4. "CREATE" 클릭

### 방법 2: ArgoCD CLI를 통한 배포

```bash
# ArgoCD Application 생성
kubectl apply -f k8s-manifests/argocd-apps/simple-webpage-app.yaml

# 동기화 상태 확인
argocd app get simple-webpage

# 수동 동기화 (자동 동기화가 비활성화된 경우)
argocd app sync simple-webpage
```

### 방법 3: kubectl로 직접 배포 (ArgoCD 없이)

```bash
# 모든 매니페스트 적용
kubectl apply -f k8s-manifests/simple-webpage/

# 배포 상태 확인
kubectl get all -n simple-webpage
```

## 🔍 배포 확인

```bash
# Pod 상태 확인
kubectl get pods -n simple-webpage

# Service 확인
kubectl get svc -n simple-webpage

# Ingress 확인 (ALB 생성 확인)
kubectl get ingress -n simple-webpage

# ALB DNS 확인
kubectl get ingress simple-webpage -n simple-webpage -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'

# 로그 확인
kubectl logs -n simple-webpage -l app=simple-webpage
```

## 🌐 접속

배포 후 다음 URL로 접속:
- https://demo.heeyun.net

> **참고**: DNS 전파까지 1-2분 소요될 수 있습니다.

## 🔧 커스터마이징

### HTML 컨텐츠 수정

`configmap.yaml` 파일의 `index.html` 부분을 수정하고 Git에 커밋하면 ArgoCD가 자동으로 배포합니다.

```bash
# 수정 후
git add k8s-manifests/simple-webpage/configmap.yaml
git commit -m "Update webpage content"
git push

# ArgoCD가 자동으로 감지하고 배포 (약 3분 이내)
```

### 도메인 변경

`ingress.yaml`에서 다음 부분을 수정:
```yaml
external-dns.alpha.kubernetes.io/hostname: your-domain.heeyun.net
```

### Replica 수 조정

`deployment.yaml`에서 다음 부분을 수정:
```yaml
spec:
  replicas: 2  # 원하는 수로 변경
```

## 🗑️ 삭제

### ArgoCD로 배포한 경우

```bash
# ArgoCD Application 삭제 (리소스도 함께 삭제됨)
kubectl delete -f k8s-manifests/argocd-apps/simple-webpage-app.yaml

# 또는 ArgoCD CLI
argocd app delete simple-webpage
```

### kubectl로 배포한 경우

```bash
# 모든 리소스 삭제
kubectl delete -f k8s-manifests/simple-webpage/

# 또는 네임스페이스 삭제
kubectl delete namespace simple-webpage
```

## 📊 ArgoCD 동기화 정책

이 애플리케이션은 다음과 같이 설정되어 있습니다:

- **자동 동기화**: Git 변경사항을 자동으로 감지하고 배포
- **자동 복구 (Self-Heal)**: 클러스터에서 수동 변경 시 Git 상태로 복구
- **자동 정리 (Prune)**: Git에서 삭제된 리소스를 클러스터에서도 삭제

## 🔐 보안 고려사항

- Ingress는 HTTPS로 자동 리다이렉트됩니다
- ACM 인증서를 사용하여 SSL/TLS 암호화
- Pod는 최소 권한으로 실행됩니다

## 📝 참고사항

- ALB 생성까지 약 2-3분 소요
- ExternalDNS가 자동으로 Route53에 DNS 레코드 생성
- 리소스 제한이 설정되어 있어 안전하게 운영 가능
