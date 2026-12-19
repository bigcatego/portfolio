#!/usr/bin/env bash
# Usage: ./deploy.sh            (uses your default AWS profile/region)
#        STACK=my-portfolio AWS_REGION=eu-west-1 ./deploy.sh
set -euo pipefail
cd "$(dirname "$0")"
STACK="${STACK:-portfolio-site}"
REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-eu-west-1}}"

echo "==> Deploying infrastructure ($STACK, $REGION)"
aws cloudformation deploy --region "$REGION" --stack-name "$STACK" \
  --template-file template.yaml --no-fail-on-empty-changeset

out() { aws cloudformation describe-stacks --region "$REGION" --stack-name "$STACK" \
  --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue" --output text; }
BUCKET=$(out BucketName); DIST=$(out DistributionId); URL=$(out SiteUrl)

echo "==> Uploading site to s3://$BUCKET"
# HTML: always revalidate. JS: cached a week.
aws s3 cp index.html "s3://$BUCKET/index.html" --cache-control "no-cache" --content-type "text/html; charset=utf-8"
aws s3 sync js "s3://$BUCKET/js" --delete --cache-control "public, max-age=604800" --content-type "application/javascript"
aws s3 sync assets "s3://$BUCKET/assets" --delete --cache-control "public, max-age=2592000"
[ -f favicon.svg ] && aws s3 cp favicon.svg "s3://$BUCKET/favicon.svg" --cache-control "public, max-age=604800" || true

echo "==> Invalidating CloudFront"
aws cloudfront create-invalidation --distribution-id "$DIST" --paths "/*" >/dev/null

echo; echo "Live at: $URL"
