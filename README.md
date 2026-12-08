# TaskList

TaskList eviduje úlohy. Frontend poskytuje web a preposiela `/api` na interný backend. Backend ukladá úlohy do MongoDB. Tri Helm charty sa používajú lokálne aj na AWS.

## Architektúra

```mermaid
flowchart TD
    browser(["Prehliadač"])

    subgraph cluster["Kubernetes v Minikube"]
        traefik["Traefik Ingress<br/>NodePort na AWS"]
        frontend["tasklist-frontend<br/>Web a proxy"]
        backend["tasklist-backend<br/>REST API · ClusterIP"]
        mongo[("tasklist-mongodb<br/>MongoDB · ClusterIP")]

        traefik -->|"HTTP"| frontend
        frontend -->|"/api"| backend
        backend -->|"Čítanie a zápis"| mongo
    end

    browser -->|"AWS cez verejnú IP EC2"| traefik
    browser -->|"Lokálne cez port-forward"| frontend

    classDef web fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef api fill:#fef3c7,stroke:#d97706,color:#78350f
    classDef data fill:#dcfce7,stroke:#16a34a,color:#14532d
    class traefik,frontend web
    class backend api
    class mongo data
```

Na AWS pripraví EC2 s Minikube Terraform. Security Group povoľuje prístup na port Traefiku zo zadanej verejnej IP. Frontend tam používa internú Service typu `ClusterIP`. MongoDB používa `emptyDir`, takže dáta pri nahradení MongoDB podu zaniknú.

## Rýchly štart v Minikube

Potrebujete Git, Docker, Minikube, kubectl a Helm 3.19 alebo kompatibilný Helm 4. Inštalácia používa verejné obrazy verzie `1.3.0` pre `linux/amd64` aj `linux/arm64`.

```bash
git clone https://github.com/filipklein5/ONPK-Semestralka.git
cd ONPK-Semestralka
# Pre opakovateľnosť použi ten istý commit alebo release tag.
git rev-parse HEAD
minikube start --driver=docker --kubernetes-version=v1.34.3 --cpus=2 --memory=3500
kubectl config current-context
./scripts/install.sh local
kubectl -n tasklist port-forward svc/tasklist-frontend 3000:3000
```

Otvorte [TaskList](http://127.0.0.1:3000) a overte, že úlohu možno vytvoriť, označiť ako splnenú a zmazať. V druhom termináli skontrolujte verziu a stav databázy.

```bash
curl -fsS http://127.0.0.1:3000/version
curl -fsS http://127.0.0.1:3000/api/info
```

`/api/info` má vrátiť `"databaseConnected":true`. MongoDB chart vytvorí prihlasovacie údaje pri prvom nasadení a zachová ich pri aktualizáciách.

## AWS na EC2

Potrebujete Terraform ≥ 1.5, prihlásenie do AWS, SSH kľúč a verejnú IPv4 adresu, z ktorej sa budete pripájať. Terraform vytvorí VPC, verejný subnet a jednu Ubuntu EC2 s Minikube. Predvolený región je `eu-north-1`. Zmeňte ho, ak vaše AWS konto povoľuje iný región. `terraform.tfvars` a Terraform state ukladajte mimo Gitu.

```hcl
# terraform/terraform.tfvars
my_ip           = "203.0.113.10" # nahraďte svojou verejnou IPv4
public_key_path = "~/.ssh/id_ed25519.pub"
# region        = "eu-central-1"
# node_port     = 30080
# name_prefix   = "onpk-demo" # pri ďalšom nasadení v rovnakom AWS účte
```

Na svojom počítači spustite tento postup. Pred aplikovaním skontrolujte výstup plánu.

```bash
export TASKLIST_REF="$(git rev-parse HEAD)"
terraform -chdir=terraform init
terraform -chdir=terraform plan -out=tasklist.tfplan
terraform -chdir=terraform apply tasklist.tfplan
terraform -chdir=terraform output -raw app_url
export TASKLIST_IP="$(terraform -chdir=terraform output -raw public_ip)"
export TASKLIST_PORT="$(terraform -chdir=terraform output -raw ingress_node_port)"

ssh "ubuntu@$TASKLIST_IP" bash -s -- "$TASKLIST_REF" "$TASKLIST_PORT" <<'REMOTE'
set -eu
cloud-init status --wait
test -f ~/READY
if [ ! -d ~/ONPK-Semestralka/.git ]; then
  git clone https://github.com/filipklein5/ONPK-Semestralka.git ~/ONPK-Semestralka
fi
cd ~/ONPK-Semestralka
git fetch origin
git switch --detach "$1"
./scripts/install.sh aws "$2"
REMOTE
```

Commit použitý na EC2 musí byť dostupný vo verejnom repozitári. URL z Terraformu smeruje na Traefik cez publikovaný NodePort. Traefik vyberá frontend Service podľa Ingressu. Prístup cez HTTP funguje z IP povolenej v Security Group. Backend a databáza majú interné služby.

```bash
APP_URL="$(terraform -chdir=terraform output -raw app_url)"
curl -fsS "$APP_URL/version"
curl -fsS "$APP_URL/api/info"
```

## Nastavenia, aktualizácia a CI/CD

Profily sú v `deploy/local` a `deploy/aws`. Obsahujú nesenzitívne hodnoty pre charty. Súbory `frontend-port` a `mongo-port` sú spoločné porty Service. Pri zmene portu backend Service upravte aj `config.backendUrl` frontendu. Port Traefiku sa berie z výstupu Terraformu. `scripts/install.sh` pripraví ConfigMapu a nasadí MongoDB, backend a frontend v tomto poradí. Rovnaký príkaz aplikujte pri upgrade s tým istým profilom.

- [Frontend chart](charts/tasklist-frontend/README.md)
- [Backend chart](charts/tasklist-backend/README.md)
- [MongoDB chart](charts/tasklist-mongodb/README.md)

Nasadenie môže spravovať buď priamy Helm vrátane Tekton CI/CD, alebo Flux. Začnite na samostatnom klastri alebo postupujte podľa migrácie v [runbooku](RUNBOOK.md).

| Režim | Príprava a spustenie |
|---|---|
| Tekton CI/CD | Na klastri s profilom pripraveným cez `scripts/configure.sh` spustite `scripts/install-ci.sh tekton`. Vytvorte registry Secret podľa runbooku a spustite `kubectl create -f tekton/11-pipelinerun-cicd.yaml`. |
| Flux | Spustite `scripts/configure.sh local` alebo `scripts/configure.sh aws <ingress-node-port>`, potom `scripts/install-ci.sh flux`. GitRepository číta verejné HTTPS, konfiguráciu prostredia číta HelmRelease z ConfigMapy. |
| Tekton GitOps | Na klastri s Fluxom nastavte aj zápisový SSH kľúč. Pripravte `tekton/21-pipelinerun-gitops.yaml` pre svoj repozitár a spustite ho cez `kubectl create`. `scripts/install-ci.sh triggers` nainštaluje aj voliteľné Triggers. |

Na EC2 s predvolenými 4 GB používajte priame nasadenie alebo Flux bez buildov. Pre Tekton buildy zvoľte klaster s väčšou pamäťou. Podrobnosti o aktuálnych obrazoch, publikovaní, migrácii, logoch, rollbacku a obnove sú v [runbooku](RUNBOOK.md).

## Zrušenie prostredia

Lokálne spustite `helm uninstall -n tasklist tasklist-frontend tasklist-backend tasklist-mongodb`. Pre Flux najprv odpojte jeho zdroj nasadenia podľa runbooku. Odstránenie Mongo podu vymaže jeho dáta.

Na AWS po prípadnom exporte dát skontrolujte správny Terraform state a spustite `terraform -chdir=terraform destroy`. Overte, že EC2 a jej EBS disk boli odstránené.
