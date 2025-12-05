# k3S_cluster_jupyterLab — README

Project Demo: 
# Kubernerters Dashboard
https://player.cloudinary.com/embed/?cloud_name=paypos&public_id=Demo-dashboard-kubernertes-ezgif.com-video-speed_hr9mgs&profile=cld-default

# Jupyter Lab sessions concept 
https://player.cloudinary.com/embed/?cloud_name=paypos&public_id=demo2-jupyter-ezgif.com-video-cutter_da794m&profile=cld-default


Résumé
- Dépôt contenant : scripts d'installation k3s, installation Helm + JupyterHub/JupyterLab (chart), et fichier de config Jupyter.
- Cible : Ubuntu Server 24.04 (serveur unique ou noeud maître k3s).

Prérequis machine (Ubuntu Server 24.04)
- Système d'exploitation : Ubuntu Server 24.04 LTS, à jour.
- Ressources (minimum / recommandé) :
  - Minimum pour tests / PoC : 2 vCPU, 6 GiB RAM, 100 GiB disque.
  - Recommandé pour usage multi-utilisateurs léger : 4 vCPU, 8–16 GiB RAM, 50 GiB disque.
  - Production/multi-users intensifs : >8 vCPU, 32+ GiB RAM, stockage selon besoins (PVCs pour données).
- Réseau / firewall :
  - Port range NodePort : 30000-32767 (si vous exposez via NodePort).
  - Pour accès par `kubectl proxy` : port 8001 (ou autre si vous modifiez).
  - Autoriser SSH (22) et tout port NodePort que vous utiliserez.
- Logiciels requis sur la machine où vous exécutez les scripts :
  - bash, curl, kubectl (le script k3s installe k3s + kubeconfig automatiquement).
  - accès root / sudo pour installation.

Contenu du dossier
- k3s_installation_script.sh — script d'installation et configuration basique k3s + Dashboard.
- helm-jhub-install.sh — installe Helm puis déploie JupyterHub/JupyterLab via chart Helm.
- jupyter-config.yaml — valeurs pour le chart JupyterHub (ex.: profils utilisateurs, storage, DummyAuthenticator).

Comment exécuter les scripts (sur le serveur Ubuntu 24.04)
1. Copier les fichiers sur le serveur (scp, sftp, ou git clone).
2. Rendre exécutables et lancer :

sudo bash -c "chmod +x k3s_installation_script.sh helm-jhub-install.sh"

# Installer k3s + Dashboard (sur le serveur)
sudo bash k3s_installation_script.sh

- Ce script :
  - Installe k3s (kubernetes léger).
  - Déploie Kubernetes Dashboard.
  - Crée le ServiceAccount `admin-user` dans `kubernetes-dashboard` et le ClusterRoleBinding (cluster-admin).
  - Tente de générer et écrire le token admin dans `/root/k8s_dashboard_token.txt`.
  - Copie kubeconfig dans `/root/kubeconfig`.

3. Vérifier le cluster :
sudo kubectl --kubeconfig=/root/kubeconfig get nodes
ou si kubectl est installé en local et configuré :
kubectl get nodes

Où trouver le token du Dashboard
- Si vous avez utilisé k3s_installation_script.sh :
  - Token écrit dans : /root/k8s_dashboard_token.txt
    sudo cat /root/k8s_dashboard_token.txt
- Commande alternative (kubectl v1.24+):
kubectl -n kubernetes-dashboard create token admin-user --duration=24h
- Fallback (anciennes versions kubectl) :
SECRET=$(kubectl -n kubernetes-dashboard get sa admin-user -o jsonpath="{.secrets[0].name}")
kubectl -n kubernetes-dashboard get secret "$SECRET" -o go-template="{{.data.token}}" | base64 -d

Comment accéder au Dashboard (3 méthodes)
1) Via kubectl proxy (simple, pas de changement Service) — accessible depuis un navigateur distant :
# Sur le serveur (ou une machine ayant kubeconfig)
kubectl proxy --address=0.0.0.0 --accept-hosts='^.*$' &

# URL (exemple)
http://<SERVER_IP>:8001/api/v1/namespaces/kubernetes-dashboard/services/https:kubernetes-dashboard:/proxy/

2) Port-forward (si vous voulez exposer un port précis) :
kubectl -n kubernetes-dashboard port-forward svc/kubernetes-dashboard 4443:443 --address 0.0.0.0 &

# Accès via https (attention certificat auto-signé)
https://<SERVER_IP>:4443/

3) Transformer le Service en NodePort (exposé via IP du noeud) :
kubectl -n kubernetes-dashboard patch svc kubernetes-dashboard -p '{"spec":{"type":"NodePort"}}'

# Récupérer NodePort
kubectl -n kubernetes-dashboard get svc kubernetes-dashboard -o jsonpath='{.spec.ports[*].nodePort}'

# Puis ouvrir:
https://<SERVER_IP>:<NODEPORT>/

Note : NodePort ouvre un port dans la plage 30000-32767 — configurez votre firewall/routeur.

Exposer manuellement services (notes pratiques)
- Vérifier services :
kubectl get svc -A
- Convertir un Service ClusterIP en NodePort :
kubectl -n <namespace> patch svc <service-name> -p '{"spec":{"type":"NodePort"}}'
- Obtenir NodePort(s) :
kubectl -n <namespace> get svc <service-name> -o yaml
- Ouvrir firewall (ufw exemple) :
sudo ufw allow 8001/tcp         # pour kubectl proxy
sudo ufw allow 4443/tcp         # port-forward example
sudo ufw allow 30000:32767/tcp  # NodePort range (si nécessaire)

Installer Helm & JupyterHub/JupyterLab (avec helm-jhub-install.sh)
1. Pré-requis :
- kubectl configuré et pointant vers le cluster (kubeconfig accessible).
- Avoir le fichier jupyter-config.yaml (fourni) dans le même dossier et l’éditer avant déploiement :
  - Remplacer proxy.secretToken par une valeur aléatoire sécurisée (ex. générer via `openssl rand -hex 32`).
  - Adapter profiles, images, storage_class, etc. selon votre infra.

2. Rendre le script exécutable et lancer :
chmod +x helm-jhub-install.sh
./helm-jhub-install.sh

3. Vérifier le déploiement :
kubectl -n jhub get all
kubectl get svc -n jhub

4. Trouver le NodePort du service proxy-public (si chart expose NodePort) :
kubectl get svc proxy-public -n jhub
# Ou chercher nodePort
kubectl get svc proxy-public -n jhub -o jsonpath='{.spec.ports[*].nodePort}'

Remarques sur jupyter-config.yaml (fourni)
- proxy.secretToken : DOIT être remplacé par un secret fort.
- DummyAuthenticator est activé (pour tests) — pour production utiliser OAuth/LDAP/etc.
- Les profils singleuser incluent storage_pvc_ensure: true avec storage_class local-path — ajuster selon votre storage provisioner.

Sécurité et production
- DummyAuthenticator n’est pas sécurisé pour production.
- Utiliser TLS/HTTPS pour accès public (ingress + cert-manager ou un reverse proxy).
- Restreindre accès aux tokens ; sauvegarder /root/k8s_dashboard_token.txt avec permissions correctes.
- Pour exposer JupyterHub publiquement, préférer Ingress (Traefik/NGINX) + cert-manager pour TLS.

Dépannage rapide
- Pods crash / init fail :
kubectl -n <ns> describe pod <pod-name>
kubectl -n <ns> logs <pod-name> [-c container]
- Problèmes stockage (PVC Pending) :
kubectl get sc
kubectl get pvc -A
- Vérifier kubelet/k3s :
sudo systemctl status k3s
journalctl -u k3s -f

Fichiers utiles et emplacement des artefacts
- Token Dashboard : /root/k8s_dashboard_token.txt (si script k3s_installation_script.sh utilisé)
- Kubeconfig : /root/kubeconfig (copié par le script k3s_installation_script.sh)
- Scripts dans ce dossier :
  - k3s_installation_script.sh
  - helm-jhub-install.sh
  - jupyter-config.yaml

Contact rapide — commandes utiles
# Voir pods
kubectl get pods -A

# Voir services
kubectl get svc -A

# Récupérer token admin (alternative)
kubectl -n kubernetes-dashboard create token admin-user --duration=24h
