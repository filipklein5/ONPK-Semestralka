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

Potrebujete Git, Docker, Minikube, kubectl a Helm 3.19 alebo kompatibilný Helm 4. Inštalácia používa verejné obrazy verzie `1.4.0` pre `linux/amd64` aj `linux/arm64`.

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

Potrebujete Terraform ≥ 1.5, Git, Python 3, prihlásenie do AWS, verejný SSH kľúč a verejnú IPv4 adresu, z ktorej sa budete pripájať. Terraform vytvorí VPC, verejnú podsieť a jednu Ubuntu EC2 s Minikube. Predvolený región je `eu-north-1` (Štokholm), pretože školský AWS účet pri pôvodnom overení nepovoľoval vytvorenie zdrojov v `eu-central-1` (Frankfurt). Ak máte oprávnenie na Frankfurt, nastavte `region = "eu-central-1"`.

Pripravte lokálne vstupy podľa vzoru.

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

V `terraform/terraform.tfvars` nahraďte ukážkovú IPv4 adresu vlastnou a overte cestu k verejnému SSH kľúču. Tieto vstupy a Terraform state uchovávajte lokálne. Prístup na SSH aj aplikačný port je obmedzený na túto adresu s maskou /32.

Z verejného checkoutu spustite:

```bash
./scripts/deploy-aws.sh
```

Skript použije aktuálny publikovaný commit, spustí Terraform, počká na aplikáciu a preverí verejnú URL vrátane čítania a dočasného CRUD testu. Uvedie výsledok a URL, ak všetky kontroly prejdú. Pri prvom štarte EC2 cloud-init automaticky pripraví Minikube, stiahne presnú revíziu, nainštaluje TaskList a preverí nasadenie v klastri. SSH slúži na diagnostiku. Koreňový EBS je šifrovaný a EC2 vyžaduje IMDSv2.

Samostatne možno použiť:

```bash
export TF_VAR_git_revision="$(git rev-parse HEAD)"
terraform -chdir=terraform init
terraform -chdir=terraform plan -out=tasklist.tfplan
terraform -chdir=terraform apply tasklist.tfplan
./scripts/verify-deployment.sh public "$(terraform -chdir=terraform output -raw app_url)"
```

Terraform apply potvrdzuje vytvorenie infraštruktúry. Cloud-init môže ešte pracovať. Pri zlyhaní kontroly postupujte podľa [runbooku](RUNBOOK.md). Ak chcete vytvoriť iba infraštruktúru, použite `-var deploy_application=false` pri samostatnom Terraform postupe.

URL z Terraformu smeruje na Traefik cez publikovaný NodePort. Traefik vyberá internú frontend Service typu ClusterIP podľa Ingressu. Backend a databáza majú interné služby. HTTP demonštrácia je určená pre testovacie dáta. Dve repliky na jednej EC2 umožňujú rozdelenie požiadaviek, pri výpadku EC2 vypadne celá aplikácia. MongoDB používa predpísané `emptyDir` a pri nahradení Mongo podu sa jeho dáta stratia.

Zmena `user_data` alebo revízie môže nahradiť EC2. Na bežné aktualizácie používajte vybraný režim CD a pred nahradením hostiteľa exportujte dáta.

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

## Kontroly a rozsah projektu

Tri kontajnerové komponenty a Helm charty, Terraform infraštruktúra, verejný deploy, automatické Secrety, Ingress, Helm testy, Tekton CI/CD a Flux GitOps tvoria základ riešenia. Docker Hub obsahuje aplikačné obrazy [frontend](https://hub.docker.com/r/filipklein5/tasklist-frontend) a [backend](https://hub.docker.com/r/filipklein5/tasklist-backend). MongoDB používa oficiálny obraz.

```bash
./scripts/test-helm-validation.sh
# Po inštalácii a port-forwarde:
./scripts/verify-deployment.sh cluster http://127.0.0.1:3000
```

Výsledky overení a stav jednotlivých integračných scenárov sú v [TESTING.md](TESTING.md). Voliteľné rozšírenia infraštruktúry (EKS, ECR a vzdialený Terraform state) sú mimo aktuálneho rozsahu.

## Zrušenie prostredia

Lokálne spustite `helm uninstall -n tasklist tasklist-frontend tasklist-backend tasklist-mongodb`. Pre Flux najprv odpojte jeho zdroj nasadenia podľa runbooku. Odstránenie Mongo podu vymaže jeho dáta.

Na AWS po prípadnom exporte dát skontrolujte správny Terraform state a spustite `terraform -chdir=terraform destroy`. Overte, že EC2 a jej EBS disk boli odstránené.
