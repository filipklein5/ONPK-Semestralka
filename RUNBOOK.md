# TaskList Runbook

## Kontrola nasadenia

Pred zásahom overte `kubectl config current-context` a vlastníka releasov. Pre Helm použite `helm list -n tasklist`. Pre Flux použite `flux get helmreleases -n tasklist`.

| Príznak | Kontrola |
|---|---|
| AWS URL neodpovedá | Overte `terraform -chdir=terraform output -raw app_url`, verejnú IP klienta v Security Group a na EC2 `cloud-init status --long`, `/var/log/onpk-bootstrap.log` a `minikube status`. Port z `ingress_node_port` musí zodpovedať mapovaniu Docker kontajnera a hodnotám Traefiku. |
| Ingress vracia 404 alebo 503 | `kubectl -n ingress-system get deploy,svc`, `kubectl get ingressclass traefik`, `kubectl -n tasklist describe ingress tasklist-frontend`. Skontrolujte host, cestu `/` a endpointy frontendu cez `kubectl -n tasklist get endpointslice`. Pri nastavenom hostname testujte aj s príslušnou hlavičkou `Host`. |
| `ImagePullBackOff` alebo `exec format error` | `kubectl -n tasklist describe pod <pod>`. Porovnajte referenciu obrazu s `docker buildx imagetools inspect <ref>` a architektúru uzla cez `kubectl get nodes -L kubernetes.io/arch`. |
| `databaseConnected: false` | `kubectl -n tasklist logs deployment/tasklist-backend` a `kubectl -n tasklist logs deployment/tasklist-mongodb`. Skontrolujte Mongo Service, jej endpointy a názvy kľúčov cez `kubectl -n tasklist describe secret tasklist-mongodb`. Backend readiness overuje HTTP proces. Pripojenie k databáze treba preveriť cez API. |
| Flux nenapreduje | `flux get sources git -n tasklist`, `flux get kustomizations -n tasklist`, `flux get helmreleases -n tasklist`. Zmeny ConfigMapy vie Flux spracovať cez label `reconcile.fluxcd.io/watch`. HelmRelease backendu závisí od MongoDB a frontend od backendu. |
| Tekton beh zlyhal | `tkn pipelinerun list -n tasklist` a `tkn pipelinerun logs -f --last -n tasklist`. Skontrolujte Tasky `git-clone` a `buildah`, dostupnú pamäť, predvolenú StorageClass a registráciu Docker Hub Secretu. |

Ak chcete obísť vonkajšiu sieť pri diagnostike, použite `kubectl -n tasklist port-forward svc/tasklist-frontend 3000:3000` a skontrolujte `/version` a `/api/info` na `127.0.0.1:3000`.

## Automatický štart EC2

```bash
terraform -chdir=terraform output -raw instance_id
terraform -chdir=terraform output -raw git_revision
terraform -chdir=terraform output -raw app_url
./scripts/verify-deployment.sh public "$(terraform -chdir=terraform output -raw app_url)"
```

Pri zlyhaní sa cez SSH prihláste na EC2 ako ubuntu. Skontrolujte `cloud-init status --long`, `sudo tail -n 100 /var/log/onpk-bootstrap.log` a `sudo cat /var/lib/onpk-bootstrap-complete`. Posledný súbor vznikne až po úspešnej internej kontrole a obsahuje požadovaný Git SHA. `~/READY` potvrdzuje pripravenosť nástrojov a klastra. Staršia cesta `/var/log/user-data.log` smeruje na bootstrap log. Pri oprave bežného nasadenia použite existujúce skripty v `~/ONPK-Semestralka` a pôvodný NodePort.

## Helm testy

Po dokončení rolloutov spustite testy v poradí MongoDB, backend a frontend. V príkazoch použite namespace a názvy releasov svojho nasadenia. Fungujú po priamom Helm alebo Tekton nasadení aj po Flux reconcile.

```bash
helm test tasklist-mongodb -n tasklist --timeout 3m &&
helm test tasklist-backend -n tasklist --timeout 3m &&
helm test tasklist-frontend -n tasklist --timeout 3m
```

Úspešný výsledok je `Succeeded` a návratový kód 0. MongoDB overí `ping` a autentifikáciu z existujúceho Secretu, backend zdravie, verziu a čítanie z databázy cez `/api/todos`, frontend verziu a odpoveď backendu cez `/api/info`. Testy používajú interné služby v oboch profiloch a nemenia aplikačné dáta. Flux má zapnuté `spec.test.enable`; Tekton CI/CD vykoná tri testy automaticky po nasadení a následne overí verzie a čítanie z DB. V GitOps režime pipeline počká aj na Ready a TestSuccess aktuálnej generácie všetkých HelmRelease. Pri zlyhaní kontrolujte pod testu aj podmienky HelmRelease.

Helm odstráni úspešný testovací pod. Neúspešný pod zostane pre diagnostiku a pri ďalšom spustení ho Helm nahradí.

```bash
kubectl -n tasklist describe pod/tasklist-backend-test
kubectl -n tasklist logs pod/tasklist-backend-test
kubectl -n tasklist get svc,endpointslice
```

Názov podu nahraďte podľa neúspešného chartu. Ak pod ešte nemá logy, v jeho udalostiach hľadajte problém so stiahnutím obrazu, naplánovaním podu alebo načítaním Secretu. Pri chybe MongoDB si cez `kubectl -n tasklist describe secret tasklist-mongodb` overte názvy kľúčov. Verejnú cestu cez AWS Ingress overte cez URL z Terraformu.

## Aktualizácia a rollback

V priamom Helm režime spustite `scripts/install.sh` s pôvodným profilom. Pri rollbacku aplikačného release zistite revíziu cez `helm history -n tasklist <release>` a vráťte ju cez `helm rollback -n tasklist <release> <rev> --wait`. Pri bežnej aktualizácii aplikácie ponechajte hodnoty a obraz MongoDB rovnaké. Zmena Mongo pod šablóny môže nahradiť pod a vymazať `emptyDir`.

Flux predvolene sleduje vetvu `main`. Zdrojová vetva Fluxu a zápisová vetva GitOps pipeline musia byť zhodné.

Pre Flux vráťte príslušný Git commit pomocou `git revert`, publikujte revert a overte stav HelmRelease. Pri zmene lokálneho profilu znovu spustite `scripts/configure.sh`. Zrušenie Flux režimu začnite odstránením Kustomization `tasklist-apps` a overte vyprázdnenie HelmRelease pred ručným nasadením. Prechod medzi správcami releasov je najjednoduchší na samostatnom klastri. Ak ho robíte na existujúcom, najprv exportujte databázu a zálohujte Secret. Odinštalovanie Mongo release môže zmazať pod aj Secret.

### Migrácia staršieho nasadenia

1. Exportujte databázu a zálohujte Secret `tasklist-mongodb`. Pri zmene `user_data` si pozrite Terraform plán. Existujúca konfigurácia môže nahradiť celý EC2 host a jeho stav. Na novú EC2 prenášajte dáta zálohou.
2. Pri prechode z priameho NodePortu na Ingress na tej istej EC2 uvoľnite port frontendu zmenou jeho Service na `ClusterIP`. Potom spustite nasadenie AWS profilu. Po zmene zostane NodePort vyhradený pre Traefik.
   ```bash
   kubectl -n tasklist patch svc tasklist-frontend --type=merge -p '{"spec":{"type":"ClusterIP","ports":[{"name":"http","port":3000,"targetPort":"http","protocol":"TCP"}]}}'
   ```
   Ak používate iný port Service, nahraďte `3000` aktuálnou hodnotou. Tento krok krátko preruší vonkajší prístup.
3. Mongo chart doplní `MONGO_URL` z doterajšieho mena a hesla. Starý bootstrap Secret `tasklist-mongo` a existujúci backend Secret ponechajte počas migrácie. Ak nový Mongo pod vznikol s prázdnymi dátami, obnovte dump a opäť overte API. Rollback pred migráciu koordinujte pre oba releasy a overte, že používajú kompatibilné Secrety.

### Export a obnova MongoDB

Pri údržbe pozastavte zápisy do aplikácie. Binárny dump uchovávajte ako citlivý súbor. Príkazy predpokladajú predvolený názov databázy `todos`.

```bash
umask 077
backup_dir=$(mktemp -d)
kubectl -n tasklist exec deployment/tasklist-mongodb -- sh -c '
  exec mongodump --archive --db todos --authenticationDatabase admin \
    --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD"
' > "$backup_dir/tasklist.archive"

kubectl -n tasklist get secret tasklist-mongodb -o json |
  jq 'del(.metadata.uid, .metadata.resourceVersion, .metadata.creationTimestamp, .metadata.managedFields)' \
  > "$backup_dir/tasklist-mongodb.secret.json"
```

Uložte tieto súbory mimo repozitára. Ak na existujúcej inštalácii chýba Secret, obnovte zálohu cez `kubectl -n tasklist create -f /cesta/tasklist-mongodb.secret.json`. Pri poškodenom Secrete obnovte hodnoty zo zálohy so zachovaním Helm vlastníctva. Pri strate zálohy môže byť potrebné čisté nasadenie a obnova dát z dumpu. Do čerstvej databázy obnovte dáta po úspešnej inicializácii Mongo podu:

```bash
kubectl -n tasklist exec -i deployment/tasklist-mongodb -- sh -c '
  exec mongorestore --archive --authenticationDatabase admin \
    --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD"
' < "$backup_dir/tasklist.archive"
```

Pri existujúcich dátach pred obnovou zvoľte postup podľa toho, ktoré kolekcie sa majú zachovať. Pri zmene `mongo-port` profil pri upgrade zmení backend pod šablónu, aby sa načítalo aktualizované URI.

## Tekton a publikovanie obrazov

V CI/CD režime Tekton číta verejný GitHub bez SSH kľúča. Docker Hub autentifikáciu pripravte s tokenom, ktorý má právo publikovať. Použite súbor `config.json` s registry prihlasovaním, ktoré funguje v klastri.

```bash
kubectl -n tasklist create secret generic dockerhub-credentials \
  --from-file=config.json=/cesta/k/config.json
kubectl create -f tekton/11-pipelinerun-cicd.yaml
tkn pipelinerun logs -n tasklist --last -f
```

Pri spoločnom behu Tekton, Flux a Triggers potrebuje Minikube dostatok pamäte (pri overení sme použili 5500 MiB). Na predvolenej 4 GB EC2 používajte priamy deploy, buildy vykonávajte v samostatnom väčšom klastri.

Ak sieť klastra blokuje verejný npm register, nastavte parameter `npm-registry` v PipelineRun na dôveryhodný mirror.

Vo vlastnom forku upravte HTTPS URL, `dockerhub-user` a podľa potreby revíziu v PipelineRun. Pre GitOps nastavte tiež zdroj vo `flux/00-source.yaml`, SSH `push-url` v PipelineRun a kľúč s právom zápisu do forku. Súbor `known_hosts` pripravte s overeným kľúčom GitHubu.

```bash
kubectl -n tasklist create secret generic git-credentials \
  --from-file=identity=/cesta/k/deploy-key --from-file=known_hosts=/cesta/k/known_hosts
kubectl create -f tekton/21-pipelinerun-gitops.yaml
```

Pre Triggers pripravte Secret `github-webhook-secret` s kľúčom `secretToken` zo súboru obsahujúceho token bez koncového nového riadka. Lokálny podpísaný test môžete vykonať cez port-forward. Filter povoľuje iba vytvorenie release tagu zo správneho repozitára; pri vlastnom forku upravte aj CEL filter.

```bash
kubectl -n tasklist create secret generic github-webhook-secret \
  --from-file=secretToken=/cesta/k/webhook-tokenu
kubectl -n tasklist port-forward svc/el-tasklist-listener 8090:8080
# V inom termináli nastavte RELEASE_TAG na existujúci Git tag vo formáte vX.Y.Z.
# ./tekton/triggers/send-push-event.sh "$RELEASE_TAG" owner/repository
```

Podpísaný event vytvorí PipelineRun pre existujúci release tag. Pri negatívnom teste skontrolujte, že nový PipelineRun nevznikol. Samotný HTTP stav EventListenera na to nestačí.

### Skutočný webhook (dočasná demonštrácia)

Po schválení testu nastavte GitHub push webhook s HTTPS adresou dočasného tunela smerujúceho výhradne na lokálny port-forward EventListenera. Použite rovnaký HMAC token ako v Kubernetes Secrete, typ obsahu application/json a udalosť push. Napríklad v samostatnom termináli spustite `cloudflared tunnel --url http://127.0.0.1:8090`. Zvoľte nový, nepoužitý Git aj Docker tag. Pri dočasnej demonštrácii použite samostatnú GitOps vetvu, nastavte ju cez `FLUX_GIT_BRANCH` a pridajte parameter `git-branch` do PipelineRun v `TriggerTemplate`. Tak referenčné multiarch obrazy v main zostanú pripnuté. Overte, že neplatný podpis, push vetvy a odstránenie tagu nevytvoria PipelineRun. Pre platný push uložte GitHub delivery ID, PipelineRun, jeho výsledky a následný Git commit Fluxu. Po demonštrácii odstráňte dočasný testovací Git tag, overte doručenie udalosti zmazania, odstráňte webhook v GitHube a ukončite tunel aj port-forward. Odstráňte tiež dočasnú vetvu a zápisový deploy key. Kubernetes API zostáva interné.

Tekton Buildah publikuje pre architektúru uzla. Preflight povoľuje build iba ak oba verejné Docker Hub repozitáre existujú a oba tagy vrátia HTTP 404. Kolízie a ostatné odpovede zablokujú build. Súbežné behy s rovnakým tagom nespúšťajte. Výsledky PipelineRun zahŕňajú Git commit, tag a oba digesty; nasadenie používa tieto digesty. Pre Tekton run použite samostatný tag, napríklad verziu s príponou `-rc.1`, aby run neprepísal multiarch tag. Pre referenčný release použite Docker Buildx s builderom pre obe platformy, `jq` a Docker Hub autentifikáciu cez `docker login`. Skript berie oba build kontexty z rovnakého Git commitu a odmieta prepísať existujúci tag:

```bash
./scripts/publish-images.sh <git-ref> <nova-verzia> <dockerhub-user>
```

Ak sieť blokuje npm registry, skript prijíma alternatívnu dôveryhodnú URL cez `NPM_REGISTRY`. Integritu balíkov overujú lockfile súbory.

Po úspechu aktualizujte tag a vypísané digesty v `deploy/backend-image.yaml` a `deploy/frontend-image.yaml` spolu. Ak publikovanie skončí po prvom obraze, pre ďalší pokus použite nový spoločný tag. Aktuálne referencie `1.4.0` sú pripnuté na overené OCI indexy pre `linux/amd64` a `linux/arm64`.

## Stop, štart a zrušenie AWS

Zo správneho Terraform state zistite IP a cez AWS konzolu zastavte alebo spustite spravovanú EC2. Po štarte sa môže zmeniť verejná IP. Aktualizujte stav cez `terraform -chdir=terraform apply -refresh-only`, prečítajte `app_url` a cez SSH skontrolujte `minikube status`. Pri zastavenom profile spustite `minikube start` s pôvodným profilom a nastaveniami.

Pri ukončení prostredia exportujte potrebné dáta, skontrolujte plán zrušenia a spustite `terraform -chdir=terraform destroy`. Overte odstránenie EC2, jej root EBS a VPC zdrojov.
