# VPC Block Public Access (BPA) exclusions for the workshop clusters' public subnets.
#
# When BPA is on in the region, internet-facing load balancers in the cluster VPC
# can't be reached. The labs curl those load balancers from outside the cluster,
# so the public subnets (kubernetes.io/role/elb=1, where the load balancers are
# placed) get a subnet-level allow-bidirectional exclusion. Private subnets and
# the VPC itself are never excluded, and the load balancers stay limited to
# INBOUND_CIDRS by their security groups. Nothing happens when BPA is off or the
# account does not allow exclusions.
#
# Each exclusion is tagged env=<cluster name>, so destroy-infrastructure (and the
# Test cleanup workflow, which runs it) can find and remove it.

# AWS allows 50 exclusions per account and Region.
BPA_EXCLUSION_LIMIT=${BPA_EXCLUSION_LIMIT:-50}
BPA_EXCLUSION_WAIT=${BPA_EXCLUSION_WAIT:-300}

bpa_exclusions_apply() {
  local mode allowed

  read -r mode allowed < <(aws ec2 describe-vpc-block-public-access-options \
    --query 'VpcBlockPublicAccessOptions.[InternetGatewayBlockMode,ExclusionsAllowed]' \
    --output text 2> /dev/null || echo "off unknown")

  [ "$mode" != "off" ] && [ "$allowed" == "allowed" ]
}

# Prints the IDs of exclusions in the given states that match the filters.
bpa_exclusion_ids() {
  local states=$1
  shift

  aws ec2 describe-vpc-block-public-access-exclusions --max-results 1000 \
    --filters "Name=state,Values=${states}" "$@" \
    --query 'VpcBlockPublicAccessExclusions[].ExclusionId' --output text
}

# Waits until none of the given exclusions is in one of the given states.
bpa_wait_exclusions() {
  local pending_states=$1 ids=$2 deadline remaining
  deadline=$(( $(date +%s) + BPA_EXCLUSION_WAIT ))

  [ -z "$ids" ] && return 0

  while true; do
    # shellcheck disable=SC2086
    remaining=$(aws ec2 describe-vpc-block-public-access-exclusions --exclusion-ids $ids \
      --query "VpcBlockPublicAccessExclusions[?contains('${pending_states}', State)].ExclusionId" \
      --output text 2> /dev/null || true)

    if [ -z "$remaining" ] || [ "$remaining" == "None" ]; then
      return 0
    fi
    if [ "$(date +%s)" -ge "$deadline" ]; then
      echo "Warning: VPC BPA exclusions still pending after ${BPA_EXCLUSION_WAIT}s: ${remaining}"
      return 0
    fi
    sleep 10
  done
}

# Creates the exclusions for one cluster's public subnets.
bpa_create_exclusions() {
  local cluster=$1 vpc_id subnets subnet arn active needed created=""

  if ! bpa_exclusions_apply; then
    return 0
  fi

  ACCOUNT_ID=${ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}
  vpc_id=$(aws eks describe-cluster --name "$cluster" --query 'cluster.resourcesVpcConfig.vpcId' --output text)
  subnets=$(aws ec2 describe-subnets \
    --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:kubernetes.io/role/elb,Values=1" \
    --query 'Subnets[].SubnetId' --output text)

  needed=0
  for subnet in $subnets; do
    arn="arn:aws:ec2:${AWS_REGION}:${ACCOUNT_ID}:subnet/${subnet}"
    if [ -z "$(bpa_exclusion_ids 'create-in-progress,create-complete,update-in-progress,update-complete' "Name=resource-arn,Values=${arn}")" ]; then
      needed=$((needed + 1))
    fi
  done

  [ $needed -eq 0 ] && return 0

  active=$(bpa_exclusion_ids 'create-in-progress,create-complete,update-in-progress,update-complete' | wc -w)
  if [ $((active + needed)) -gt "$BPA_EXCLUSION_LIMIT" ]; then
    echo "Warning: ${active} VPC BPA exclusions already exist, adding ${needed} would exceed ${BPA_EXCLUSION_LIMIT}. Skipping, so ${cluster}'s internet-facing load balancers will not be reachable"
    return 0
  fi

  for subnet in $subnets; do
    arn="arn:aws:ec2:${AWS_REGION}:${ACCOUNT_ID}:subnet/${subnet}"
    if [ -n "$(bpa_exclusion_ids 'create-in-progress,create-complete,update-in-progress,update-complete' "Name=resource-arn,Values=${arn}")" ]; then
      continue
    fi
    echo "Creating VPC BPA exclusion for public subnet ${subnet} of ${cluster}"
    created="$created $(aws ec2 create-vpc-block-public-access-exclusion \
      --subnet-id "$subnet" \
      --internet-gateway-exclusion-mode allow-bidirectional \
      --tag-specifications "ResourceType=vpc-block-public-access-exclusion,Tags=[{Key=Name,Value=${cluster}-public},{Key=env,Value=${cluster}},{Key=created-by,Value=eks-workshop-v2}]" \
      --query 'VpcBlockPublicAccessExclusion.ExclusionId' --output text)"
  done

  bpa_wait_exclusions "create-in-progress" "$created"
}

# Deletes every exclusion tagged with one of the given cluster names, whether or
# not the cluster still exists.
bpa_delete_exclusions() {
  local cluster ids deleting=""

  for cluster in "$@"; do
    ids=$(bpa_exclusion_ids 'create-in-progress,create-complete,create-failed,update-in-progress,update-complete,update-failed' \
      "Name=tag:env,Values=${cluster}" "Name=tag:created-by,Values=eks-workshop-v2" 2> /dev/null || true)
    for id in $ids; do
      echo "Deleting VPC BPA exclusion ${id} of ${cluster}"
      aws ec2 delete-vpc-block-public-access-exclusion --exclusion-id "$id" > /dev/null || true
      deleting="$deleting $id"
    done
  done

  bpa_wait_exclusions "delete-in-progress" "$deleting"
}
