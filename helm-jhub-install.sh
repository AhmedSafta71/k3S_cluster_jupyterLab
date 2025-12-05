#!/bin/bash
set -e

###############################################################################
# 1. INSTALLER HELM
#    Helm est le gestionnaire de packages Kubernetes (équivalent apt/yum).
###############################################################################

echo "[1/5] Installation de Helm..."

# Télécharger le script officiel
curl https://raw.githubusercontent.com/helm/helm/master/scripts/get-helm-3 > get_helm.sh
chmod +x get_helm.sh

# Installation
./get_helm.sh

echo "Helm installé avec succès"
helm version


###############################################################################
# 2. AJOUTER LE REPO JUPYTERHUB
#    Le chart officiel permet de déployer JupyterHub/JupyterLab sur Kubernetes.
###############################################################################

echo "[2/5] Ajout du dépôt Helm JupyterHub..."

helm repo add jhub https://jupyterhub.github.io/helm-chart/
helm repo update

echo "Dépôt Helm jhub ajouté"


###############################################################################
# 3. CRÉER LE NAMESPACE JHUB (si pas encore créé)
###############################################################################

echo "[3/5] Création du namespace jhub..."

kubectl create namespace jhub 2>/dev/null || echo "Namespace déjà existant"

echo "✔ Namespace jhub prêt"


###############################################################################
# 4. UTILISER UN FICHIER DE CONFIG POUR INSTALLER JUPYTERLAB
#    Le fichier fourni s'appelle: jupyter-config.yaml
#    Exemple minimal :
#
#  hub:
#    config:
#      JupyterHub:
#        admin_access: true
#
#  proxy:
#    secretToken: "<générer un token>"
#
###############################################################################

CONFIG_FILE="jupyter-config.yaml"

if [ ! -f "$CONFIG_FILE" ]; then
  echo "ERREUR: Le fichier $CONFIG_FILE est introuvable !"
  echo "Créez-le avant d'exécuter ce script."
  exit 1
fi

echo "[4/5] Installation de JupyterHub + JupyterLab via Helm..."

helm upgrade --install jhub jupyterhub/jupyterhub \
  --namespace jhub \
  --values $CONFIG_FILE

echo "✔ JupyterHub/JupyterLab installé"


###############################################################################
# 5. AFFICHER L'URL D'ACCÈS (K3s expose automatiquement en NodePort)
###############################################################################

echo "[5/5] Informations sur le service JupyterHub :"
kubectl get svc -n jhub

echo ""
echo " Installation terminée !"
echo "Si vous êtes sur K3s + WSL :"
echo "➡ Accédez à JupyterHub via :  http://127.0.0.1:<NodePort>"
echo "Pour trouver le NodePort :"
echo "   kubectl get svc proxy-public -n jhub"