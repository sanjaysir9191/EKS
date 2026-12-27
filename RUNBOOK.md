# EKS dev cluster: run order

Run from the repository root. These steps create paid AWS resources.

## 0. Log in
    export AWS_PROFILE=eks-lab
    aws sso login
    aws sts get-caller-identity

## 1. State bucket (once)
    terraform -chdir=bootstrap init
    terraform -chdir=bootstrap apply

If you already created the bucket with the AWS CLI, skip this step.
The bootstrap folder keeps its own local state file. Do not commit it.

## 2. VPC, EKS and Karpenter IAM
    cp envs/dev/terraform.tfvars.example envs/dev/terraform.tfvars
    curl -s https://checkip.amazonaws.com   # put this IP/32 in terraform.tfvars

    ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
    terraform -chdir=envs/dev init -backend-config="bucket=tfstate-eks-${ACCOUNT_ID}-aps1"
    terraform -chdir=envs/dev fmt -check
    terraform -chdir=envs/dev validate
    terraform -chdir=envs/dev plan -out=tfplan
    terraform -chdir=envs/dev apply tfplan

## 3. Connect
    aws eks update-kubeconfig --region ap-south-1 --name eks-dev
    kubectl get nodes
    kubectl get pods -A

## 4. Install Karpenter
    helm upgrade --install karpenter oci://public.ecr.aws/karpenter/karpenter \
      --version 1.15.4 --namespace kube-system \
      --set settings.clusterName=eks-dev \
      --set settings.interruptionQueue="$(terraform -chdir=envs/dev output -raw karpenter_queue_name)" \
      --set nodeSelector.role=system \
      --set dnsPolicy=Default \
      --wait

    kubectl apply -f k8s/karpenter-nodepool.yaml

## 5. Test autoscaling
    kubectl apply -f k8s/test-scale.yaml
    kubectl scale deployment inflate --replicas=4
    kubectl get nodeclaims -w
    kubectl scale deployment inflate --replicas=0

## Destroy (WARNING: deletes the cluster and VPC)
Remove Karpenter nodes first, or EC2 instances can be left running and billing.

    kubectl delete -f k8s/test-scale.yaml
    kubectl delete -f k8s/karpenter-nodepool.yaml
    kubectl get nodeclaims            # wait until none remain
    helm uninstall karpenter -n kube-system
    terraform -chdir=envs/dev plan -destroy
    terraform -chdir=envs/dev destroy

## Before using this for production
- single_nat_gateway = false and deletion_protection = true
- Private-only API endpoint, reached through VPN or a runner inside the VPC
- Separate AWS account and separate state
- Pin add-on versions and the node AMI
- Commit .terraform.lock.hcl
