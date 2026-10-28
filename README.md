# ONPK semestrálka – TaskList

Zadanie: aplikáciu TaskList (frontend, backend, MongoDB) zabaliť do kontajnerov, nasadiť cez Helm do Kubernetes a overiť, že všetko funguje. V tomto repozitári je hotová časť 1 (kontajnerizácia), časť 2 (Helm) a časť 3 (CI/CD).

Docker Hub:
- https://hub.docker.com/r/filipklein5/tasklist-backend
- https://hub.docker.com/r/filipklein5/tasklist-frontend

## Čo je v repozitári

```
backend/        zdrojáky backendu + Dockerfile + .dockerignore
frontend/       zdrojáky frontendu + Dockerfile + .dockerignore
charts/
  tasklist-frontend/   Helm chart frontendu
  tasklist-backend/    Helm chart backendu
  tasklist-mongodb/    Helm chart databázy
tekton/         Tekton pipelines, RBAC a Triggers (CI/CD)
flux/           Flux GitRepository a HelmReleases (GitOps)
```

Každý chart má vlastné README s popisom parametrov. Zdrojové kódy aplikácie som nemenil, len som ich skopíroval zo zadania.

## 1. Kontajnerizácia

Oba Dockerfiles vychádzajú z `node:20-alpine`, inštalujú len produkčné závislosti (`npm install --omit=dev`), kopírujú len zdrojáky, deklarujú port (8080 backend, 3000 frontend) a spúšťajú aplikáciu cez `CMD`. Žiadna konfigurácia ani heslá nie sú v image, všetko sa číta z premenných prostredia. Kontajner beží pod používateľom `node`, nie ako root.

Používam `npm install` a nie `npm ci`, lebo v repozitári nie je `package-lock.json`.

### Build a push

```bash
export DH_USER=filipklein5
docker login -u "$DH_USER"

cd backend
docker build -t ${DH_USER}/tasklist-backend:1.0.0 -t ${DH_USER}/tasklist-backend:1.0 .
cd ../frontend
docker build -t ${DH_USER}/tasklist-frontend:1.0.0 -t ${DH_USER}/tasklist-frontend:1.0 .
cd ..

docker push --all-tags ${DH_USER}/tasklist-backend
docker push --all-tags ${DH_USER}/tasklist-frontend
```

Tagy sú semver (`1.0.0` a `1.0`), `latest` nepoužívam.

### Multi-arch images

Images som bildoval na Macu (arm64), ale cloud (EC2 s minikube) je zvyčajne amd64, kde by arm64 image skončil s `exec format error`. Preto sú obe images na Docker Hube zbuildované pre `linux/amd64` aj `linux/arm64` pod rovnakými tagmi. Predvolený docker driver multi-arch nepodporuje, treba builder s driverom `docker-container`:

```bash
docker buildx create --name multiarch --driver docker-container

for c in backend frontend; do
  docker buildx build --builder multiarch --platform linux/amd64,linux/arm64 \
    -t ${DH_USER}/tasklist-$c:1.0.0 -t ${DH_USER}/tasklist-$c:1.0 --push $c
done

docker buildx rm multiarch
```

`--push` je nutný, lebo multi-arch image sa nedá uložiť do lokálneho Dockera, ide rovno do registry. Platformy v registry vidno cez `docker buildx imagetools inspect ${DH_USER}/tasklist-backend:1.0.0`. Jednoduchý `docker build` z predošlého kroku stačí na lokálne overenie.

### Overenie image

Backend: `docker run --rm -d --name be -p 8080:8080 -e APP_VERSION=1.0.0 filipklein5/tasklist-backend:1.0.0` a potom `curl localhost:8080/api/info`. Vráti verziu a `databaseConnected: false`, čo je správne, databáza vtedy ešte neexistuje.

Frontend: to isté na porte 3000, stránka sa vykreslí a v pätičke hlási, že backend nie je dostupný.

### Poradie inštrukcií v Dockerfile a rýchlosť buildu

Zadanie odporúča vyskúšať, ako poradie príkazov v Dockerfile ovplyvní čas buildu, tak som to skúsil na backende.

Postup: v `backend/server.js` som pridal na koniec jeden riadok komentára (kód sa tým nezmenil, len súbor je iný) a znova buildol image.

**Správne poradie** (najprv `COPY package.json` + `npm install`, až potom `COPY server.js`):
build trval asi **2 sekundy**. Docker videl, že sa `package.json` nezmenil, takže vrstvy s `npm install` zobral z cache (v logu je `CACHED`) a prebudoval sa len posledný krok, ktorý kopíruje `server.js`.

**Zlé poradie** (`COPY server.js` pred `npm install`):
Docker tentoraz cache pri `npm install` nepoužil, lebo sa zmenil `server.js`, ktorý sa kopíroval skôr. Znamená to, že sa všetky balíky sťahovali odznova, hoci sa závislosti vôbec nezmenili. Čakal som takmer **2 a pol minúty** (2:44) a build nakoniec skončil chybou pri `npm install` (`UNABLE_TO_VERIFY_LEAF_SIGNATURE`, sieť, na ktorej som bol, podvrhuje certifikáty). Presný čas úspešného buildu teda nemám. Aj tak je rozdiel dobre vidieť: v prvom prípade bol `npm install` z cache a trvalo to sekundy, v druhom sa spúšťal odznova a trvalo to minúty.

Záver: kód, ktorý sa mení často (`server.js`), patrí do Dockerfile až za inštaláciu závislostí, ktoré sa menia zriedka. Pri každej drobnej úprave tak ušetrím minúty čakania.

Po experimente som zmeny vrátil späť (`git checkout server.js Dockerfile`), v repozitári ostáva pôvodné správne poradie.

### `.dockerignore`

V `backend/` aj `frontend/` je `.dockerignore`, ktorý vynecháva `node_modules`, `.git`, `.env` a podobné veci z build contextu.

Porovnanie som robil na backende. Najprv som si lokálne spravil `npm install`, aby tam bol `node_modules` (13 MB), a potom som dvakrát buildol s `--no-cache --progress=plain`, raz s `.dockerignore` a raz bez neho (premenovaný na `.dockerignore.off`):

| | transferring context | veľkosť image |
|---|---|---|
| s `.dockerignore` | 3,67 kB | 146 MB |
| bez `.dockerignore` | 3,96 kB | 146 MB |

Veľkosť image je rovnaká, čo sedí, lebo Dockerfile kopíruje len konkrétne súbory (`package.json` a `server.js`), takže `.dockerignore` obsah image nemení. Čakal som, že sa viditeľne zmenší aspoň build context, ale rozdiel je len 0,3 kB. Moderný BuildKit totiž posiela do buildu len tie súbory, ktoré Dockerfile reálne kopíruje, takže `node_modules` sa nepošle ani bez `.dockerignore`. Rozdiel 0,3 kB sú súbory `Dockerfile`, `README.md` a `.dockerignore`, ktoré sa bez vylúčenia započítajú. So starším builderom by bol rozdiel veľký (celých 13 MB), tak tam by sa `.dockerignore` oplatilo hlavne kvôli rýchlosti a kvôli tomu, aby sa do image nedostalo nechcené (`.env`, `.git`).

Pri prvom meraní bez `.dockerignore` mi vyšlo len 63 B. To bol inkrementálny prenos zmien oproti predošlému buildu, nie celý context, takže som pred druhým meraním vyčistil cache buildu (`docker builder prune -af`).

## 2. Helm

Tri samostatné charty v `charts/`. Názvy (`tasklist-frontend`, `tasklist-backend`, `tasklist-mongodb`) sú zároveň názvami Service v klastri, takže frontend vidí backend na `http://tasklist-backend:8080`. Release sa preto volá rovnako ako chart.

- **Frontend:** 2 repliky, `BACKEND_URL` a `APP_VERSION` z hodnôt, typ Service je parameter (`service.type`, predvolene NodePort), aby sa ten istý chart dal použiť v minikube, na EC2 aj v EKS.
- **Backend:** 2 repliky, Service je vždy ClusterIP. `MONGO_URL` ide vždy zo Secretu (chart ho vytvorí z `mongo.url`, ktorú zadám až pri nasadení), `INSTANCE_NAME` sa berie z názvu podu.
- **MongoDB:** oficiálny `mongo:7`, jedna replika, Service ClusterIP, Secret s prihlasovacími údajmi vytvorí chart, dáta v `emptyDir`.

Heslo do databázy nikde v gite nie je. Zadáva sa ako hodnota pri `helm upgrade --install` (v CI/CD to bude secret premenná). Negenerujem ho v chart-e, lebo by sa pri každom upgrade zmenilo a backend by sa prestal pripájať.

`APP_VERSION` je rovnaký ako `image.tag`, takže stačí odovzdať jeden tag.

Bonusy: `values.schema.json` (zakazuje `latest`, kontroluje typy), `resources` a liveness/readiness sondy na `/healthz` (backend nemá `/readyz`).

### Kontrola

```bash
helm lint charts/tasklist-frontend
helm lint charts/tasklist-backend --set mongo.url=mongodb://root:x@h/
helm lint charts/tasklist-mongodb --set auth.rootPassword=abcdefgh1234
```

Backend bez `mongo.url` a mongodb bez `auth.rootPassword` sa nevyrenderujú, je to zámer.

## Nasadenie do minikube

```bash
minikube start --cpus=2 --memory=3500
export MONGO_PASSWORD=<heslo>   # necommitovať

helm upgrade --install tasklist-mongodb charts/tasklist-mongodb \
  --namespace tasklist --create-namespace \
  --set auth.rootPassword="$MONGO_PASSWORD"

helm upgrade --install tasklist-backend charts/tasklist-backend -n tasklist \
  --set image.tag=1.0.0 \
  --set mongo.url="mongodb://root:${MONGO_PASSWORD}@tasklist-mongodb:27017/?authSource=admin"

helm upgrade --install tasklist-frontend charts/tasklist-frontend -n tasklist \
  --set image.tag=1.0.0

# otvorenie (príkaz musí ostať bežať)
minikube service tasklist-frontend -n tasklist --url
```

## Čo som overil

- V pätičke stránky je `connected`, `web 1.0.0`, `api 1.0.0` a názov podu backendu.
- Úlohu sa dá pridať, označiť ako splnenú a vymazať.
- **Load balancing:** po `kubectl scale deployment/tasklist-backend --replicas=3` sa po obnovení stránky mení názov podu v pätičke.
- **Typ Service je parameter:** `--set service.type=ClusterIP` zmení Service bez zásahu do šablóny.
- **Výpadok závislosti:** po `kubectl scale deployment/tasklist-mongodb --replicas=0` backend nespadol, len stavový riadok hlásil chybu. Po vrátení na 1 repliku sa pripojil sám (dáta sa stratili, sú v `emptyDir`).
- **Bezpečnosť:** `MONGO_URL` je v Deploymente cez `secretKeyRef`, nie ako `value`. V gite nie je žiadne heslo.

## Na čo som narazil

- **Chyba certifikátov (`UNABLE_TO_VERIFY_LEAF_SIGNATURE`).** `npm install` v `docker build` a neskôr aj štart minikube padali, lebo sieť, na ktorej som bol, podvrhovala certifikáty a kontajnery sa nevedeli pripojiť k registrom. Vyriešilo sa to zmenou siete.
- **Pamäť pre minikube.** Docker Desktop mal len 3916 MB, takže `--memory=4096` neprešlo. Použil som `--memory=3500`. Minikube zároveň nedovolí zmeniť pamäť existujúceho klastra, takže bolo treba `minikube delete` a nový štart.
- **Frontend pody sa reštartovali (0/1 Running).** V `values.yaml` frontendu som mal v sondách preklep `/healtz` namiesto `/healthz`. Sonda dostávala 404, pod nikdy nebol Ready a kubelet ho zabíjal. Zistil som to z `kubectl describe pod`, kde bola vidieť cesta sondy.

## 3. CI/CD

Použil som Tekton. Beží priamo v minikube, takže pipeline nasadzuje do klastra, v ktorom sama beží, a nič z klastra nemusí byť dostupné z internetu. Definície sú v `tekton/`, GitOps časť v `flux/`.

```
tekton/
  00-rbac.yaml                ServiceAccount tasklist-pipeline + Role (len namespace tasklist)
  10-pipeline-cicd.yaml       CI + CD: build, push, helm upgrade --install, overenie verzie
  11-pipelinerun-cicd.yaml    spustenie (kubectl create)
  20-pipeline-gitops.yaml     CI + zapis tagu do gitu, nasadenie robi Flux
  21-pipelinerun-gitops.yaml
  triggers/                   EventListener, TriggerBinding, TriggerTemplate, skript na test
flux/
  00-source.yaml              GitRepository + Kustomization (bootstrap, aplikuje sa rucne)
  apps/                       HelmRelease pre mongodb, backend, frontend
```

### Príprava (jednorazovo)

- Minikube bežal s 3,9 GB pamäte, na Tekton + Flux + dva buildy naraz to nestačilo, preto `minikube start --cpus=4 --memory=6g`.
- Tekton Pipelines v1.17.1, Dashboard v0.73.0, catalog tasky `git-clone` a `buildah` 0.9 do namespace `tasklist`.
- Prístupy sú v Kubernetes Secretoch v namespace `tasklist`, nikde v gite ani v definícii pipeline:

```bash
# Docker Hub: access token (nie heslo), v config.json
kubectl create secret generic dockerhub-credentials -n tasklist --from-file=config.json=<cesta>/config.json
# SSH deploy key s právom zápisu (clone aj push), pridaný cez: gh repo deploy-key add ... --allow-write
kubectl create secret generic git-credentials -n tasklist \
  --from-file=id_ed25519=<kluc> --from-file=identity=<kluc> --from-file=known_hosts=<known_hosts>
# heslo do MongoDB pre helm a Flux
kubectl create secret generic tasklist-mongo -n tasklist \
  --from-literal=rootPassword="$MONGO_PASSWORD" \
  --from-literal=mongoUrl="mongodb://root:${MONGO_PASSWORD}@tasklist-mongodb:27017/?authSource=admin"
```

- `dockerhub-credentials` je pripojený k ServiceAccountu `tasklist-pipeline` a zároveň sa mountuje ako workspace pre buildah.
- RBAC je `Role` iba v namespace `tasklist` (services, secrets, configmaps, deployments, čítanie podov a eventov), nie ClusterRole. Overenie: `kubectl auth can-i get secrets -n default --as system:serviceaccount:tasklist:tasklist-pipeline` vráti `no`.

### Pipeline `tasklist-ci-cd`

1. `fetch-source`: `git-clone` cez SSH deploy key (repo je zatiaľ privátne).
2. `resolve-version`: určí semver verziu. Z git tagu (`v1.1.1` → `1.1.1`), inak z parametra `version`, inak `0.0.0-<sha>`. Hodnota musí vyhovieť semver regexu, `latest` sa nikdy nepoužije. Výsledok ide ďalej ako Tekton result.
3. `build-backend` a `build-frontend` paralelne: `buildah` zbuilduje a pushne `docker.io/filipklein5/tasklist-{backend,frontend}:<verzia>`.
4. `deploy`: `helm lint` a `helm upgrade --install` všetkých troch chartov s `--set image.tag=<verzia>`. `APP_VERSION` sa v chartoch odvodzuje z `image.tag`, takže stačí jeden tag. Heslo a `mongo.url` idú zo Secretu `tasklist-mongo` cez `secretKeyRef`.
5. `verify`: volá `/version` frontendu a `/api/info` backendu a porovná verziu s tou, ktorú pipeline nasadzovala. Ak nesedí, task zlyhá, takže zelená pipeline s bežiacou starou verziou sa nestane.

```bash
kubectl apply -f tekton/10-pipeline-cicd.yaml
kubectl create -f tekton/11-pipelinerun-cicd.yaml       # create, nie apply (generateName)
tkn pipelinerun logs -f --last -n tasklist
```

### Overenie, že pipeline naozaj nasadila novú verziu

Pred nasadením bola v pätičke `web 1.0.0 · api 1.0.0`. Po behu s tagom `1.1.0` (a v ňom nový tmavý vzhľad) `web 1.1.0 · api 1.1.0` a task `verify` potvrdil rovnakú verziu priamo z klastra. Potom som otestoval verziu z git tagu: `git tag v1.1.1 && git push origin v1.1.1`, parameter `revision: v1.1.1` a prázdny `version`, výsledok `1.1.1`. Počas rolloutu bolo vidno, ako sa v pätičke striedajú názvy starých a nových podov.

### Bonus: GitOps cez Flux

Pipeline `tasklist-gitops` robí rovnaké kroky 1 až 3, ale nenasadzuje. Zapíše nový `image.tag` do `flux/apps/tasklist-{backend,frontend}.yaml` (`yq`), commitne ako `chore: release <verzia>` a pushne do `main`. Flux (`GitRepository` raz za minútu + `HelmRelease` s `reconcileStrategy: Revision` a `dependsOn` mongodb → backend → frontend) nasadí zmenu sám. Posledný task `verify` počká až 5 minút, kým sa nová verzia objaví v klastri. Heslo do databázy berie Flux cez `valuesFrom` zo Secretu `tasklist-mongo`, v gite nie je.

Prechod z priameho helm nasadenia na Flux: `helm uninstall` troch releasov (Flux cudzie releasy neprevezme) a `kubectl apply -f flux/00-source.yaml`. Po prechode sa pipeline `tasklist-ci-cd` nesmie spúšťať, bila by sa s Fluxom.

Rollback GitOps spôsobom: `git revert` bot commitu a push, Flux vráti predošlú verziu. Image novej verzie ostane v registry, ale nič naň neodkazuje.

### Bonus: automatické spustenie push eventom (Tekton Triggers)

`EventListener tasklist-listener` prijíma GitHub `push` eventy, `github` interceptor overí HMAC podpis (token v Secrete `github-webhook-secret`) a `cel` interceptor pustí cez iba tagy `refs/tags/v*`. Spustí sa `tasklist-gitops` s revíziou z eventu. Bot commit do `main` je push do vetvy, takže nič nezacyklí. Skutočný GitHub webhook sa nedostane do lokálneho minikube bez tunela, preto event simulujem podpísaným požiadavkom:

```bash
kubectl port-forward -n tasklist svc/el-tasklist-listener 8090:8080
./tekton/triggers/send-push-event.sh v1.2.1
```

Negatívne testy: event so zlým podpisom (`X-Hub-Signature-256: sha256=0000`) aj platne podpísaný event s tagom `latest` (nezačína na `v`) skončili s `202 Accepted`, ale žiadny nový PipelineRun nevznikol. EventListener vracia 202 aj vtedy, keď interceptor event zahodí, takže rozhoduje zoznam z `tkn pipelinerun list`, nie HTTP kód.

### Na čo som narazil

- **Pamäť minikube.** Pre Tekton, Flux a dva buildy naraz nestačilo 3,9 GB.
- **`localhost` a port-forward.** Na macOS sa `localhost` rozloží aj na IPv6 (`[::1]`) a spojenie sa zahodilo (`connection reset by peer`). S `127.0.0.1` všetko ide.
- **`minikube service --url`.** Tunel musí ostať bežať a po rolloute sa môže pokaziť (spojenie prijme, ale neodpovie). Spoľahlivejší je `kubectl port-forward svc/tasklist-frontend 3000:3000`.
- **Komentáre v zsh.** V interaktívnom zsh `# yes` na konci príkazu nie je komentár, `kubectl auth can-i` ho dostal ako argument a zlyhal.
- **`package-lock.json`.** Lokálny `npm install` ho vytvoril. Do gitu som ho nedal, repo ho zámerne nemá (`npm install`, nie `npm ci`).
- **Helm 4 lokálne, Helm 3 v pipeline.** Lokálne mám Helm 4, pipeline používa `alpine/helm:3.16`. Upgrade releasov nasadených lokálne prešiel bez problémov.
- **Architektúra images.** Buildah v pipeline buduje architektúru uzla (arm64 v minikube na Macu). Na EC2 (amd64) v časti 4 to pipeline zbuilduje pre amd64.
