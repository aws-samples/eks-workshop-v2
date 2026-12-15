---
title: "コントロールプレーンログの設定"
sidebar_position: 30
tmdTranslationSourceHash: 'ee398629ee236e3364b121ae4e137a14'
---

クラスターログタイプはそれぞれ個別に有効にすることができ、このラボではすべてを有効にしています。

EKSコンソールでこの設定を確認してみましょう：

<ConsoleButton url="https://console.aws.amazon.com/eks/home#/clusters/eks-workshop?selectedTab=cluster-logging-tab" service="eks" label="EKSコンソールを開く"/>

**Observability**タブには、クラスターのコントロールプレーンログの現在の設定が表示されます：

![EKS Console Observability Tab](/docs/observability/logging/cluster-logging/logging-cluster-observability-tab.webp)
![EKS Console Control Plane Tab](/docs/observability/logging/cluster-logging/logging-cluster-control-plane-logging-tab.webp)

**Manage**ボタンをクリックすることで、ロギング設定を変更することができます：

![Enable Logging](/docs/observability/logging/cluster-logging/logging-cluster-enable-control-plane-logging.webp)

また、EKS APIを通じてクラスター単位でEKSコントロールプレーンログを有効にすることもできます。これは通常、TerraformやCloudFormationを使用して設定されますが、このラボでは`aws` CLIを使用して機能を有効にすることができます：

更新はバックグラウンドで実行されるため、コマンドはすぐに更新IDを返します。このIDを保持し、`describe-update`で更新を確認し、ステータスが`InProgress`の間は待機してから、クラスターからロギング設定を読み取ります：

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

ご覧のとおり、クラスターログタイプはそれぞれ個別に有効にすることができ、このラボではすべてを有効にしています。

EKSコンソールでこの設定を確認してみましょう：

<ConsoleButton url="https://console.aws.amazon.com/eks/home#/clusters/eks-workshop?selectedTab=cluster-logging-tab" service="eks" label="EKSコンソールを開く"/>

**Observability**タブには、クラスターのコントロールプレーンログの現在の設定が表示されます：

![EKS Console Logging Tab](/docs/observability/logging/cluster-logging/logging-cluster-logging-tab.webp)

**Manage**ボタンをクリックすることで、ロギング設定を変更することができます：

![Enable Logging](/docs/observability/logging/cluster-logging/logging-cluster-enable-logging.webp)

:::info
CDK Observability Acceleratorを使用している場合は、[CDK Observability Builder](https://aws-quickstart.github.io/cdk-eks-blueprints/builders/observability-builder/#supported-methods)をチェックしてください。これはEKSクラスターのすべてのコントロールプレーンログ機能を有効にし、CloudWatchに保存することをサポートしています。
:::
