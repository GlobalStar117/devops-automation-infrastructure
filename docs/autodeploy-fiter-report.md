## DevOps Automation Infrastructure and n8n Auto‑Deploy (Fiter) – Report

### Scope
- Document the infrastructure project in `devops-automation-infrastructure` (Terraform, scripts, deployment flow)
- Describe the n8n workflow used to auto-deploy Fiter (Apache Fineract on AWS EKS) with field mappings, validation, cloning, fixes, and execution

### High‑Level Architecture
```mermaid
graph TD;
  A["Developer / Web Form"] --> B["n8n Workflow"]
  B --> C["AWS credential validation (S3 getAll)"]
  B --> D["Clone Fiter template repo"]
  B --> E["Fix Terraform references/constraints"]
  B --> F["Execute create.sh non-interactively"]
  F --> G["Provision AWS (VPC/RDS/EKS/Helm/ArgoCD)"]
  G --> H["Outputs: domain, namespace, logs"]
```

### Project Overview (this repo)
- **Directory** `devops-automation-infrastructure/`
  - `deploy.sh`: end‑to‑end provisioner (backend → EKS → n8n). Generates `backend.conf`, applies Terraform, waits for readiness, prints `n8n_domain`/`n8n_namespace`.
  - `deploy-n8n.sh`: focused deploy for only the n8n platform using the existing backend/cluster.
  - `cleanup-and-redeploy.sh`: teardown utilities for namespace/terraform/cluster cleanup.
  - `docs/deployment-guide.md`: step‑by‑step guide (prereqs, backend config, Terraform apply, DNS, credentials, workflow import, troubleshooting).
  - `n8n-kubernetes-hosting/`: reference docs and notes on executing commands in n8n containers.
  - `scripts/integration/fineract-deployment-wrapper.sh`: wrapper that automates `create.sh` using `expect` and structured flags.
  - `terraform/`
    - `backend-setup/`: S3+DynamoDB state/lock backend.
    - `eks-cluster/`: EKS cluster provisioning with `cluster_name`/`cluster_endpoint` outputs.
    - `n8n-deployment/`: n8n application on Kubernetes with `n8n_domain`/`n8n_namespace` outputs (consumed in scripts).

### Key Deployment Scripts
- **`deploy.sh`**
  - Validates CLI tools and AWS identity
  - Applies `backend-setup`, `eks-cluster`, `n8n-deployment` in sequence
  - Updates kubeconfig; waits for nodes and n8n deployment readiness
  - Prints access details and next steps
- **`deploy-n8n.sh`**
  - Deploys just the n8n Terraform stack using an existing cluster/backend; generates defaults if missing
- **`cleanup-and-redeploy.sh`**
  - Deletes `n8n-automation` namespace, destroys Terraform stacks, optionally removes EKS cluster
- **`scripts/integration/fineract-deployment-wrapper.sh`**
  - CLI flags: client, env, DB type, VPC CIDR, DB instance, region, GitHub org/repo, repo path
  - Validates repo and `create.sh`, validates AWS identity, then runs `create.sh` via `expect` prompts and logs to `/tmp/fineract-deployment-*.log`

### n8n Workflow – Auto‑deploy Fiter
This report reflects your provided workflow (“My workflow”) and aligns it with the repository’s `workflow.json` where applicable.

- **Trigger: Fineract Deployment Form** (`formTrigger`)
  - Fields:
    - Client Name (required)
    - Environment: dev/staging/prod (required)
    - AWS Region: us‑east‑1/us‑east‑2/us‑west‑1/us‑west‑2/eu‑west‑1
    - Database Instance Type: db.t3.small/medium/large, db.r5.large
    - VPC CIDR Block
    - Fineract Domain
    - Deploy ArgoCD: yes/no
    - AWS Access Key (required)
    - AWS Secret Key (password, required)

- **Prepare Deployment Parameters** (`set`)
  - Maps form inputs to canonical names with sane defaults:
    - `client_name`, `environment` (default `dev`), `aws_region` (default `us‑east‑1`)
    - `db_instance` (default `db.t3.small`), `vpc_cidr` (default `172.16.0.0/16`)
    - `fineract_domain` (default `fineract.example.com`), `deploy_argocd` (default `yes`)
    - `aws_access_key`, `aws_secret_key`

- **Validate AWS Credentials** (`awsS3.getAll`)
  - Uses configured AWS credentials in n8n (your workflow references stored creds named "AWS account"). Continues on fail to feed the IF check.

- **Check AWS Validation** (`if`)
  - Proceeds if no error in the previous node’s JSON, otherwise follows failure branch.

- **Validation Success** (`set`)
  - Sets `validation_status=success`, computes `bucket_count`, `ready_for_deployment=true`.

- Optional (in your workflow): **Cleanup previous Clone** (`executeCommand`)
  - Removes and recreates `/tmp/fineract-deploy-<client>-<env>` to ensure a clean workspace

- **Clone Private Repository** (`git.clone`)
  - Clones `https://github.com/GlobalStar117/fiter-template` (as per your workflow) into the temp directory
  - Uses stored Git credentials (your workflow references creds named "Git account")

- **Prepare Script Execution** (`set`)
  - Builds:
    - `deployment_script`: path to `create.sh` inside the cloned repo
    - `client_env_vars`: env string mapping all form fields to variables expected by `create.sh`
    - `aws_credentials`: env exports for access/secret keys

- **Fix Terraform** (`executeCommand`)
  - Normalizes Terraform modules and minimum version across all `*.tf` files in the cloned tree:
    ```bash
    find . -name "*.tf" -type f | while read file; do \
      sed -i 's|git::git@github.com:|git::https://github.com/|g' "$file"; \
      sed -i 's|git::ssh://git@github.com/|git::https://github.com/|g' "$file"; \
      sed -i 's/required_version = "1.9.0"/required_version = ">= 1.5.0"/g' "$file"; \
    done
    ```

- **Execute Fineract Deployment** (`executeCommand`)
  - Exports AWS env and runs `create.sh` non‑interactively by piping answers to the script’s prompts (client, env, confirmation, VPC CIDR, DB instance, region, domain, etc.).

- **Deployment Complete** (`set`)
  - Emits final metadata: `deployment_status`, client/env/region/domain, captured `stdout` from the execution, and a timestamp.

- **Failure Path**
  - **Validation Failed** (`set`): Sets `validation_status=failed`, captures error message and halts further steps.

#### Credentials used by workflow
- AWS: stored n8n credentials referenced as "AWS account"
- Git: stored n8n credentials referenced as "Git account"

Update node credentials in n8n if your local names differ.

### Alternatives inside this repo
- Instead of direct `create.sh` execution, you can call the wrapper: `scripts/integration/fineract-deployment-wrapper.sh` which:
  - Accepts structured flags (no prompt emulation) and runs `create.sh` via `expect`
  - Logs entire run to `/tmp/fineract-deployment-*.log`

### How to Run (summary)
1. Provision n8n (optional if already running)
   - `./deploy.sh` or `./deploy-n8n.sh`
2. In n8n UI
   - Import your workflow JSON
   - Create credentials for AWS and Git and attach them to the respective nodes
3. Test a deployment
   - Open the Form URL or run manually
   - Provide inputs (client, env, VPC CIDR, DB instance, region, domain, ArgoCD flag, AWS keys)
   - Monitor execution, then verify AWS/EKS resources and outputs

### Security Notes
- Keep AWS and Git credentials in n8n Credentials store; do not hard‑code
- Rotate credentials regularly; prefer IAM roles where viable
- Validate inputs; never pass untrusted values to shell without sanitization

### Troubleshooting
- n8n pod or ingress issues: see `docs/deployment-guide.md` (kubectl logs, ingress, DNS)
- Workflow execution errors: inspect node logs and captured `stdout/stderr`
- Backend/cluster issues: confirm Terraform state backend, EKS connectivity, IAM permissions

### References
- `devops-automation-infrastructure/README.md`
- `devops-automation-infrastructure/docs/deployment-guide.md`
- `devops-automation-infrastructure/scripts/integration/fineract-deployment-wrapper.sh`
- `devops-automation-infrastructure/n8n-kubernetes-hosting/HOW_TO_RUN_COMMANDS.md`
- Your provided n8n workflow JSON (form + validation + clone + fix + execute) 