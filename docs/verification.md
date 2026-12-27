# Verify public access prevention and log delivery

Run after deployment using Bash and AWS CLI v2. Use a development profile that assumes the member role and an archive profile with read access to the logs. Keep the management profile active for checking the trail. Record the time of the test in UTC.

## Check the account controls

```bash
export AWS_PROFILE=landing-management
region=$(terraform -chdir=organization output -json landing_zone | jq -r .region)
dev=$(aws sts get-caller-identity --profile landing-dev --query Account --output text)
aws s3control get-public-access-block --profile landing-dev --region "$region" --account-id "$dev"
aws cloudtrail get-trail-status --region "$region" --name "$(terraform -chdir=security output -raw trail_arn)"
```

Expect all four public access flags to be true. Check that IsLogging is true and inspect LatestDeliveryTime and LatestDeliveryError. Repeat the S3 check for staging, production and archive with the corresponding profiles.

## Demonstrate a blocked public policy

The following Bash subshell creates a fresh, empty bucket in development, attempts to grant public read access, and deletes the bucket on exit. It checks the development account ID and all four account-level controls before the attempt. It requires jq and a profile with permission to create, configure and remove the test bucket.

```bash
(
  set -euo pipefail
  export AWS_PROFILE=landing-dev
  config=$(terraform -chdir=organization output -json landing_zone)
  export AWS_REGION=$(jq -r .region <<< "$config")
  account=$(aws sts get-caller-identity --query Account --output text)
  [[ "$account" == "$(jq -r .account_ids.development <<< "$config")" ]]
  aws s3control get-public-access-block --account-id "$account" |
    jq -e '.PublicAccessBlockConfiguration | [.BlockPublicAcls, .BlockPublicPolicy, .IgnorePublicAcls, .RestrictPublicBuckets] | all'

  bucket="landing-demo-$account-$(date +%s)"
  aws s3 mb "s3://$bucket"
  trap 'aws s3 rb "s3://$bucket"' EXIT
  policy=$(jq -nc --arg arn "arn:aws:s3:::$bucket/*" \
    '{Version:"2012-10-17",Statement:[{Effect:"Allow",Principal:"*",Action:"s3:GetObject",Resource:$arn}]}')
  if result=$(aws s3api put-bucket-policy --bucket "$bucket" --policy "$policy" 2>&1); then
    echo "Unexpected success. Removing policy." >&2
    aws s3api delete-bucket-policy --bucket "$bucket"
    exit 1
  fi
  printf '%s\n' "$result"
  [[ "$result" == *AccessDenied* && "$result" == *BlockPublicPolicy* ]]
)
```

The expected result is AccessDenied with a message identifying BlockPublicPolicy. A generic denial can also come from missing IAM permissions. Inspect the error before attributing it to S3 Block Public Access.

## Confirm delivery to the archive

Allow time for CloudTrail delivery. Find the development account's log objects using the organization prefix.

```bash
config=$(terraform -chdir=organization output -json landing_zone)
org=$(jq -r .organization_id <<< "$config")
dev=$(jq -r .account_ids.development <<< "$config")
region=$(jq -r .region <<< "$config")
bucket=$(terraform -chdir=security output -raw audit_bucket)
prefix="AWSLogs/$org/$dev/CloudTrail/$region/$(date -u +%Y/%m/%d)/"
aws s3 ls "s3://$bucket/$prefix" --profile landing-archive
```

Choose a log file from the time of the test. If the UTC date changed, use the date of the attempt. Replace the filename below with the selected filename.

```bash
aws s3 cp "s3://$bucket/${prefix}FILE.json.gz" - --profile landing-archive |
  gzip -dc | jq '.Records[] | select(.eventName == "PutBucketPolicy") | {eventTime, eventName, errorCode}'
```

Match the event timestamp to the attempt. For a portfolio demo, publish the denial reason and matching event time after redacting identifiers. Keep raw logs and credentials private.
