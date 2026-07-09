data "aws_caller_identity" "current" {}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  # v21: cluster_name -> name, cluster_version -> kubernetes_version
  name               = var.cluster_name
  kubernetes_version = var.cluster_version

  # v21: cluster_endpoint_public_access -> endpoint_public_access
  endpoint_public_access = true

  # v21: cluster_addons -> addons
  # v21: most_recent defaults to true, resolve_conflicts_on_create defaults to "NONE"
  addons = {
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
    external-dns = {
      addon_version = var.external_dns_version
    }
  }

  vpc_id                   = module.vpc.vpc_id
  subnet_ids               = module.vpc.private_subnets
  control_plane_subnet_ids = module.vpc.public_subnets

  # v21: cluster_enabled_log_types -> enabled_log_types
  enabled_log_types = ["api", "audit", "authenticator", "controllerManager", "scheduler"]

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

  # EKS Access Entry 사용 (ConfigMap 대신)
  enable_cluster_creator_admin_permissions = true

  # Karpenter가 Security Group을 찾을 수 있도록 태그 추가
  node_security_group_tags = {
    "karpenter.sh/discovery" = var.cluster_name
  }

  tags = var.tags
}
