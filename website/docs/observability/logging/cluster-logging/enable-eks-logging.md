---
title: "Configuring control plane logs"
sidebar_position: 30
---

You can enable each of the cluster log types individually, and in this lab we're enabling everything.

Let's take a look at this configuration in the EKS console:

<ConsoleButton url="https://console.aws.amazon.com/eks/home#/clusters/eks-workshop?selectedTab=cluster-logging-tab" service="eks" label="Open EKS console"/>

The **Observability** tab shows the current configuration for control plane logs for the cluster:

![EKS Console Observability Tab](/docs/observability/logging/cluster-logging/logging-cluster-observability-tab.webp)
![EKS Console Control Plane Tab](/docs/observability/logging/cluster-logging/logging-cluster-control-plane-logging-tab.webp)

You can alter the logging configuration by clicking the **Manage** button:

![Enable Logging](/docs/observability/logging/cluster-logging/logging-cluster-enable-control-plane-logging.webp)

You can also enable EKS control plane logs on a per-cluster basis through the EKS API. This will often be configured using Terraform or CloudFormation, but in this lab we can use the AWS CLI to enable the functionality:

The update runs in the background, so the command returns an update ID straight away. We keep that ID, check the update with `describe-update`, wait while its status is `InProgress`, and then read the logging configuration back from the cluster:

```bash hook=cluster-logging timeout=300
$ export UPDATE_ID=$(aws eks update-cluster-config \
    --region $AWS_REGION \
    --name $EKS_CLUSTER_NAME \
    --logging '{"clusterLogging":[{"types":["api","audit","authenticator","controllerManager","scheduler"],"enabled":true}]}' \
    --query 'update.id' --output text)
$ aws eks describe-update --name $EKS_CLUSTER_NAME --update-id $UPDATE_ID
{
    "update": {
        "id": "6d73515c-f5e7-4288-9e55-480e9c6dd084",
        "status": "InProgress",
        "type": "LoggingUpdate",
        "params": [
            {
                "type": "ClusterLogging",
                "value": "{\"clusterLogging\":[{\"types\":[\"api\",\"audit\",\"authenticator\",\"controllerManager\",\"scheduler\"],\"enabled\":true}]}"
            }
        ],
        "createdAt": "2023-05-25T19:33:16.622000+00:00",
        "errors": []
    }
}
$ while [[ "$(aws eks describe-update --name $EKS_CLUSTER_NAME --update-id $UPDATE_ID --query 'update.status' --output text)" == "InProgress" ]]; do echo "Waiting for the logging update to complete..."; sleep 10; done
$ aws eks describe-cluster --name $EKS_CLUSTER_NAME --query 'cluster.logging'
{
    "clusterLogging": [
        {
            "types": [
                "api",
                "audit",
                "authenticator",
                "controllerManager",
                "scheduler"
            ],
            "enabled": true
        }
    ]
}
```

As you can see we can enable each of the cluster log types individually, and in this lab we're enabling everything.

Let's take a look at this configuration in the EKS console:

<ConsoleButton url="https://console.aws.amazon.com/eks/home#/clusters/eks-workshop?selectedTab=cluster-logging-tab" service="eks" label="Open EKS console"/>

The **Observability** tab shows the current configuration for control plane logs for the cluster:

![EKS Console Logging Tab](/docs/observability/logging/cluster-logging/logging-cluster-logging-tab.webp)

You can alter the logging configuration by clicking the **Manage** button:

![Enable Logging](/docs/observability/logging/cluster-logging/logging-cluster-enable-logging.webp)

:::info
If you are using the CDK Observability Accelerator then check out the [CDK Observability Builder](https://aws-quickstart.github.io/cdk-eks-blueprints/builders/observability-builder/#supported-methods) which supports enabling all control plane logging features for EKS clusters and storing them in CloudWatch.
:::
