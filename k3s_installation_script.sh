#!/bin/bash
set -euo pipefail

echo "=== Mise à jour du système ==="
apt update -y && apt upgrade -y

echo "=== Installation k3s ==="
curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--write-kubeconfig-mode 644 --disable traefik" sh -

echo "=== Vérification des services ==="
systemctl enable k3s
systemctl status k3s --no-pager || true

echo "=== kubectl disponible ==="
kubectl get nodes

echo "=== Installation du Kubernetes Dashboard ==="
kubectl apply -f https://raw.githubusercontent.com/kubernetes/dashboard/v2.7.0/aio/deploy/recommended.yaml

echo "=== Création du compte admin ==="
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ServiceAccount
metadata:
  name: admin-user
  namespace: kubernetes-dashboard
EOF

cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: admin-user
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: cluster-admin
subjects:
- kind: ServiceAccount
  name: admin-user
  namespace: kubernetes-dashboard
EOF

echo "=== Attente du Dashboard ==="
for i in $(seq 1 60); do
  if kubectl -n kubernetes-dashboard get pods | grep -E "kubernetes-dashboard.*Running" >/dev/null 2>&1; then
    echo "Dashboard prêt."
    break
  fi
  echo "Attente 5s…"
  sleep 5
done

echo "=== Génération token admin ==="
TOKEN=$(kubectl -n kubernetes-dashboard create token admin-user --duration=24h 2>/dev/null || true)

if [ -z "$TOKEN" ]; then
  echo "Mode fallback (ancienne version kubectl)"
  SECRET=$(kubectl -n kubernetes-dashboard get sa admin-user -o jsonpath="{.secrets[0].name}")
  TOKEN=$(kubectl -n kubernetes-dashboard get secret "$SECRET" -o go-template="{{.data.token}}" | base64 -d)
fi

echo "$TOKEN" > /root/k8s_dashboard_token.txt
chmod 600 /root/k8s_dashboard_token.txt
echo "Token écrit dans /root/k8s_dashboard_token.txt"

echo "=== Export kubeconfig ==="
cp /etc/rancher/k3s/k3s.yaml /root/kubeconfig
chmod 600 /root/kubeconfig

echo "=== Installation terminée ==="

echo ""
echo "IP du serveur détectée :"
IP=$(hostname -I | awk '{print $1}')
echo "➡️  $IP"
echo ""

echo "Pour lancer le dashboard en accès distant :"
echo "kubectl proxy --address=0.0.0.0 --accept-hosts='^.*$' &"
echo ""
echo "Puis ouvrir sur votre machine :"
echo "➡️  http://$IP:8001/api/v1/namespaces/kubernetes-dashboard/services/https:kubernetes-dashboard:/proxy/"
echo ""
echo "TOKEN (copier-coller dans login du Dashboard) :"
echo "cat /root/k8s_dashboard_token.txt"
