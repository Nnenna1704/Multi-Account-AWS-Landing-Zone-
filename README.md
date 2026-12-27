# Multi-Account AWS Landing Zone with Terraform

A five-account AWS foundation for separating workloads, enforcing private S3 access, and collecting audit logs outside workload accounts. The repository includes a credential-free test suite and a live verification runbook.

[![Terraform checks](https://github.com/Nnenna1704/Multi-Account-AWS-Landing-Zone-/actions/workflows/terraform.yml/badge.svg)](https://github.com/Nnenna1704/Multi-Account-AWS-Landing-Zone-/actions/workflows/terraform.yml)

## Architecture

```mermaid
flowchart LR
    M["Management account"] --> O["AWS Organizations"]
    O --> S["Sandbox OU"]
    O --> P["Production OU"]
    O --> A["Security OU"]
    S --> D["Development"]
    S --> T["Staging"]
    P --> R["Production"]
    A --> L["Log Archive"]
    M --> C["Multi-Region organization trail"]
    C --> B["Versioned S3 audit bucket"]
    L --- B
    G["SCP protecting S3 settings and membership"] -.-> S
    G -.-> P
    G -.-> A
```

| Control | Implementation |
| --- | --- |
| Account isolation | Four member accounts in three OUs. Development and staging share a policy boundary but have separate IAM and billing boundaries. |
| Public access prevention | All four S3 Block Public Access flags are enabled in each member account. The SCP protects those settings after initialization. |
| Audit coverage | CloudTrail records read and write management events across Regions, including global service events. Log file validation is enabled. |
| Log delivery | A dedicated bucket accepts CloudTrail writes only from the expected trail ARN and into two approved prefixes. TLS, S3-managed encryption, versioning and bucket owner enforcement are enabled. |
| Retention | Current objects expire after 365 days. Noncurrent versions expire after 30 days. Versioning supports recovery but does not provide immutable storage. |

## Try it locally

Install Terraform 1.14.x and clone the repository. The tests use mock providers, including for simulated applies. They require internet access to download the pinned provider and run without AWS credentials.

```bash
for root in organization security; do
  terraform -chdir="$root" init -backend=false -input=false -lockfile=readonly
  terraform -chdir="$root" validate
  terraform -chdir="$root" test
done
```

The test suites check account placement, email uniqueness, account ID isolation, policy coverage, log delivery permissions and organization identity. GitHub Actions runs these checks and formatting on pull requests and pushes to main.

## Deploy and verify

[Deployment guide](docs/deployment.md) · [Public access and audit demo](docs/verification.md)

Start with a dedicated, standalone management account in the commercial AWS partition. The first configuration creates the organization and accounts. The second assumes the bootstrap role in those accounts, configures protections, and creates the organization trail. Separate state keeps account creation independent of member role availability.

The demo attempts to publish a disposable bucket in development, checks for an explicit denial, then verifies that the management event reaches the archive. The runbook distinguishes expected results from evidence collected in a live account.

## Operating boundaries

- The SCP applies to member accounts. Management account principals and service-linked roles are outside its scope. Keep management access tightly controlled.
- The baseline assumes a new organization. Existing organizations require a separate import and migration plan.
- CloudTrail captures management events. S3 object-level data events are outside this configuration.
- The bootstrap role has administrator access. Restrict who can assume it and use short-lived sessions. Neither workflow runs a deployment.

## References

[AWS Organizations SCP behavior](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps.html) · [S3 Block Public Access](https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html) · [CloudTrail organization bucket policy](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/create-s3-bucket-policy-for-cloudtrail.html)
