data "aws_caller_identity" "current" {}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = var.cluster_name
  cluster_version = var.cluster_version

  cluster_endpoint_public_access = true

  cluster_addons = {
    coredns = {
      addon_version = var.coredns_version
    }
    kube-proxy = {
      addon_version = var.kube_proxy_version
    }
    vpc-cni = {
      addon_version = var.vpc_cni_version
    }
    aws-ebs-csi-driver = {
      addon_version            = var.ebs_csi_driver_version
      service_account_role_arn = module.ebs_csi_driver_irsa.iam_role_arn
    }
    eks-pod-identity-agent = {
      addon_version = var.pod_identity_agent_version
    }
  }

  vpc_id                   = module.vpc.vpc_id
  subnet_ids               = module.vpc.private_subnets
  control_plane_subnet_ids = module.vpc.public_subnets

  # 클러스터 로깅
  cluster_enabled_log_types = ["api", "audit", "authenticator", "controllerManager", "scheduler"]

  # Fargate Profiles
  fargate_profiles = {
    karpenter = {
      name = "karpenter"
      selectors = [
        { namespace = "karpenter" }
      ]
    }
    coredns = {
      name = "coredns"
      selectors = [
        {
          namespace = "kube-system"
          labels = {
            k8s-app = "kube-dns"
          }
        }
      ]
    }
  }

  # EKS Managed Node Group
  eks_managed_node_groups = {
    main = {
      name = "${var.cluster_name}-node-group"

      instance_types = [var.node_instance_type]
      capacity_type  = "ON_DEMAND"

      min_size     = var.node_min_size
      max_size     = var.node_max_size
      desired_size = var.node_desired_size

      disk_size = 20

      # AMI 설정
      ami_type = "AL2023_x86_64_STANDARD"
      # ami_release_version을 명시하지 않으면 최신 AMI 사용
      # 업데이트 방법: terraform apply 실행 시 자동으로 최신 AMI 감지
      
      # 업데이트 전략 설정 (안전한 Rolling Update)
      update_config = {
        max_unavailable = 1  # 동시에 업데이트할 노드 수 (1개씩)
      }

      labels = {
        role = "worker"
      }

      tags = merge(
        var.tags,
        {
          Name = "${var.cluster_name}-node"
        }
      )
    }
  }

  # EKS Access Entry 사용 (ConfigMap 대신)
  enable_cluster_creator_admin_permissions = true

  # Karpenter가 Security Group을 찾을 수 있도록 태그 추가
  node_security_group_tags = {
    "karpenter.sh/discovery" = var.cluster_name
  }

  tags = var.tags
}
