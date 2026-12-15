---
title: "NodePoolのセットアップ"
sidebar_position: 30
tmdTranslationSourceHash: e937349e59c436cf224d25315e5837de
---

Karpenterの設定は`NodePool` CRD（Custom Resource Definition）の形式で提供されます。単一のKarpenter `NodePool`は、さまざまな形状のPodを処理できます。Karpenterは、ラベルやアフィニティなどのPod属性に基づいてスケジューリングとプロビジョニングの決定を行います。クラスターには複数の`NodePool`を設定できますが、ここではまずデフォルトのものを宣言します。

Karpenterの主な目的の一つは、キャパシティ管理を簡素化することです。他の自動スケーリングソリューションに慣れている方は、Karpenterが**グループレス自動スケーリング**と呼ばれる異なるアプローチを取っていることに気づくかもしれません。従来の他のソリューションでは、**ノードグループ**の概念を制御要素として使用し、提供されるキャパシティの特性（オンデマンド、EC2 Spot、GPUノードなど）を定義し、クラスター内のグループの希望するスケールを制御していました。AWSでは、ノードグループの実装は[Auto Scaling groups](https://docs.aws.amazon.com/autoscaling/ec2/userguide/AutoScalingGroup.html)に対応しています。Karpenterを使用すると、異なるコンピュートニーズを持つ複数のタイプのアプリケーションを管理する際に発生する複雑さを回避できます。

まずはKarpenterが使用するカスタムリソースを適用することから始めましょう。最初に、一般的なキャパシティ要件を定義する`NodePool`を作成します：

::yaml{file="manifests/modules/autoscaling/compute/karpenter/nodepool/nodepool.yaml" paths="spec.template.metadata.labels,spec.template.spec.requirements, spec.limits"}

1. `NodePool`に、すべての新しいノードにKubernetesラベル`type: karpenter`を付けて起動するよう指示しています。これにより、デモンストレーションの目的でKarpenterのノードをPodで特定してターゲットにできます
2. [NodePool CRD](https://karpenter.sh/docs/concepts/nodepools/)は、インスタンスタイプやゾーンなどのノードプロパティの定義をサポートしています。この例では、`karpenter.sh/capacity-type`を設定してKarpenterがプロビジョニングするインスタンスを当初はオンデマンドインスタンスに限定し、さらに`node.kubernetes.io/instance-type`で特定のインスタンスタイプのサブセットに限定しています。[利用可能な他のプロパティ](https://karpenter.sh/docs/concepts/scheduling/#selecting-nodes)についてはこちらで確認できます。ワークショップ中にさらにいくつか取り上げます。
3. `NodePool`は、それによって管理されるCPUとメモリの量に制限を定義できます。この制限に達すると、Karpenterはその特定の`NodePool`に関連する追加のキャパシティをプロビジョニングしなくなり、コンピュート全体の上限を設けることができます。

また、AWS固有の設定を提供する`EC2NodeClass`も必要です：

::yaml{file="manifests/modules/autoscaling/compute/karpenter/nodepool/nodeclass.yaml" paths="spec.role,spec.subnetSelectorTerms,spec.tags"}

1. KarpenterによってプロビジョニングされるEC2インスタンスに適用されるIAM roleを割り当てます
2. `subnetSelectorTerms`を使用して、KarpenterがEC2インスタンスを起動するサブネットを検索できます。ここでは、クラスターのプライベートサブネットを選択しています。これらのタグは、ワークショップ用に提供されている関連するAWSインフラストラクチャに自動的に設定されています。`securityGroupSelectorTerms`は、EC2インスタンスにアタッチされるセキュリティグループに対して同様の機能を果たします。
3. 作成されるEC2インスタンスに適用されるタグのセットを定義し、アカウンティングとガバナンスを可能にします。

これで、Karpenterがクラスターのキャパシティのプロビジョニングを開始するために必要な基本的な要件を提供できました。

次のコマンドで`NodePool`と`EC2NodeClass`を適用します：

```bash timeout=180
$ kubectl kustomize ~/environment/eks-workshop/modules/autoscaling/compute/karpenter/nodepool \
  | envsubst | kubectl apply -f-
```

ワークショップを通じて、以下のコマンドでKarpenterのログを確認し、その動作を理解できます：

```bash
$ kubectl logs -l app.kubernetes.io/instance=karpenter -n karpenter | jq '.'
```
