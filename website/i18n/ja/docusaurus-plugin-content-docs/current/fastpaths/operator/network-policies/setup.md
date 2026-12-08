---
title: "ラボのセットアップ"
sidebar_position: 60
tmdTranslationSourceHash: 'f982e5fb3a3c28f24b315565bea55916'
---

このラボでは、ラボクラスターにデプロイされたサンプルアプリケーションのネットワークポリシーを実装します。サンプルアプリケーションのコンポーネントアーキテクチャを以下に示します。

<img src={require('@site/static/img/sample-app-screens/architecture.webp').default}/>

Karpenter のラボを終えたばかりの場合、ノードの統合 (consolidation) によってサンプルアプリケーションの Pod が新しいノードへ移動している最中の可能性があります。続行する前に、すべてのサンプルアプリケーションの Pod が Ready になるまで待機してください。

```bash timeout=310
$ kubectl wait --for=condition=Ready --timeout=300s pods -l app.kubernetes.io/created-by=eks-workshop -A
```

サンプルアプリケーションの各コンポーネントは、独自の namespace に実装されています。例えば、**'ui'** コンポーネントは **'ui'** namespace にデプロイされ、**'catalog'** Web サービスと **'catalog'** MySQL データベースは **'catalog'** namespace にデプロイされています。

現在、定義されたネットワークポリシーはなく、サンプルアプリケーション内のどのコンポーネントも他のコンポーネントや外部サービスと通信できます。例えば、'catalog' コンポーネントは 'checkout' コンポーネントと直接通信できます。以下のコマンドを使用してこれを検証できます。

```bash
$ kubectl exec deployment/catalog -n catalog -- curl -s http://checkout.checkout/health | jq
{
  "status": "ok",
  "info": {
    "chaos": {
      "status": "up"
    }
  },
  "error": {},
  "details": {
    "chaos": {
      "status": "up"
    }
  }
}
```

EKS Auto Mode クラスターでネットワークポリシーを有効にするために必要な構成変更を行いましょう。そのために、クラスターにネットワーキングを提供する VPC container network interface (CNI) の ConfigMap を作成します。

::yaml{file="manifests/modules/fastpaths/operators/network-policies/vpc-cni-policies.yaml" paths="data.enable-network-policy-controller"}

1. これにより、vpc-cni プラグインでネットワークポリシーコントローラーが有効になります

この構成を適用します。

```bash timeout=180
$ kubectl apply -f ~/environment/eks-workshop/modules/fastpaths/operators/network-policies/vpc-cni-policies.yaml
```

それでは、サンプルアプリケーションのネットワークトラフィックフローをより適切に制御できるように、いくつかのネットワークルールを実装しましょう。

