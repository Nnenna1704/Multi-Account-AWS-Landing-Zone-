# Deployment

Use a new, standalone AWS account with billing configured, MFA enabled, and enough organization quota for five accounts including management. Prepare four unique email addresses that have never been used for AWS accounts. Check service quotas and current CloudTrail and S3 pricing before applying. Account creation is persistent and can take several minutes per account.

## 1. Prepare credentials and state

Use a temporary management account session with permission to create the organization, OUs, accounts, service-linked roles, policies and trail, and to assume the member account roles. The examples use Bash, AWS CLI v2 and Terraform 1.14.x. Run from the repository root.

```bash
export AWS_PROFILE=landing-management
aws sts get-caller-identity
cp organization/terraform.tfvars.example organization/terraform.tfvars
```

Replace the example emails and account ID. Select a home Region. Both roots default to local state for a lab. For shared use, configure an encrypted, versioned S3 backend with state locking and restricted access before initialization. Use a separate state key for each root. Store state, plans and account inputs securely.

## 2. Create the organization

```bash
terraform -chdir=organization init -lockfile=readonly
terraform -chdir=organization plan -out=organization.tfplan
terraform -chdir=organization apply organization.tfplan
terraform -chdir=organization output -json landing_zone > security/landing.auto.tfvars.json
```

Review the plan before applying. Expect one organization, three OUs and four accounts. Wait for the accounts and their bootstrap roles to become available. The exported JSON contains the Region, account IDs, organization ID and OU IDs. Refresh it after any change to the organization outputs.

## 3. Apply the member baseline and audit trail

```bash
terraform -chdir=security init -lockfile=readonly
terraform -chdir=security plan -out=security.tfplan
terraform -chdir=security apply security.tfplan
terraform -chdir=security output
```

The management session assumes OrganizationAccountAccessRole in each member account. Each provider checks its expected account ID. Terraform sets all four S3 controls in every member before attaching the SCP to the three OUs. CloudTrail uses an ARN-scoped bucket policy in the archive account.

If role propagation or service initialization delays the apply, check the AWS account status, wait for propagation, and create a fresh plan against the existing state. After a successful apply, run the [verification procedure](verification.md).

## 4. Maintain the baseline

Run a plan for each root to detect drift. The SCP prevents changing the account-wide S3 public access block, including through the member administrator role. If a setting drifts, use a reviewed maintenance window to temporarily detach the affected policy attachment from management, restore the settings, reattach the policy and verify the result. Check other accounts in the affected OU during the window.

The organization, accounts, audit bucket and account-level blocks have Terraform destruction protection. For retirement, inventory member resources, preserve required logs, and follow the AWS account closure procedure. Removing an account from an organization can leave it active with independent billing. Retain state until the retirement process is complete.
