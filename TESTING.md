# Overenie TaskList

Vydanie aplikačných obrazov 1.4.0 bolo vytvorené 18. 12. 2026 zo zdrojového commitu `c530b6d664f148e406dbef14cffeb8194f259bce`. Skript `scripts/publish-images.sh HEAD 1.4.0 filipklein5` publikoval oba OCI indexy a overil platformy linux/amd64 a linux/arm64.

| Obraz | Digest OCI indexu |
|---|---|
| tasklist-backend:1.4.0 | `sha256:b32440407bf60a5df103d66b025fe7a91c95a8b5a5355347ff84b7ceb458f045` |
| tasklist-frontend:1.4.0 | `sha256:6a4d5deb46ec76f8803380301c80b4dd1a4f16d9a5d16c0c4e4ad23f4b94a716` |

| Scenár | Príkaz alebo kritérium | Výsledok 18. 12. 2026 |
|---|---|---|
| Helm validácia | `scripts/test-helm-validation.sh` | Lint a render 3 chartov × 2 profily; 42 negatívnych prípadov odmietnutých. |
| Serverová validácia | `helm template ... -f deploy/<profil>/<komponent>.yaml \| kubectl apply --dry-run=server -f -` | Všetkých 6 kombinácií úplne zlúčených profilov vrátane pripnutých digestov úspešných na dočasnom Minikube v1.34.3. |
| Terraform | `terraform -chdir=terraform validate` | Úspešná validácia. |
| Samostatný frontend | Web, verzia, stav nedostupného API | PASS: po škálovaní backendu na 0 web aj /version HTTP 200, /api/info HTTP 503; po návrate backendu 2/2. |
| Samostatný backend | `/api/info` bez DB | PASS: samostatný lokálny kontajner 1.4.0, databaseConnected=false, /healthz HTTP 200, /api/todos HTTP 503. |
| Čistý lokálny klaster | Všetky releasy a Helm testy | PASS: všetky tri Helm testy Succeeded, Minikube v1.34.3 arm64. |
| CRUD a viac replík | `scripts/verify-deployment.sh` | PASS: CRUD cez frontend, samostatné spojenia priamo na backend Service potvrdili dva rôzne backend pody. Port-forward na frontend zaznamenal jednu inštanciu. |
| Výpadok a návrat DB | Stabilný backend, obnovené čítanie | PASS: pri MongoDB 0 replík databaseConnected=false a /api/todos HTTP 503; po obnovení 1 repliky prešiel celý CRUD test, backend pody aj počty reštartov ostali rovnaké. Samostatný test oneskoreného štartu MongoDB potvrdil automatické pripojenie a čítanie bez reštartu backendu. |
| Helm upgrade | Secret zachová prihlasovacie údaje | PASS: po opakovanom install.sh local ostal SHA-256 serializovaných Secret data rovnaký. |
| Tekton CI/CD | Nový tag, úspech Helm testov, verzie a digesty | PASS: PipelineRun tasklist-ci-cd-run-7777l, tag 1.4.0-ci.20261218; build, Helm deploy, všetky Helm testy, verify úspešné. |
| GitOps a Flux | Manuálny GitOps PipelineRun, následný Flux reconcile a Helm testy | PASS: po oprave PipelineRun tasklist-gitops-run-88x4k, verzia 1.4.0-gitops.20261218.2; všetky tri HelmRelease Ready=True, TestSuccess=True, digesty nasadených obrazov zhodné s výsledkami pipeline. |
| GitHub webhook | Skutočný tag push s HTTPS | Čaká na schválený test. Podpísaný simulovaný trigger vytvoril práve jeden PipelineRun pre platný event. Neplatný podpis, push vetvy, cudzí repozitár, odstránenie tagu a chybný tag nevytvorili žiadny. |
| AWS z čistého stavu | Verejná URL, bez ručného SSH | PASS: nový EC2 z revízie `cba9de11374ebcec07bfba20c38536c450e0f0a2`; automatický cloud-init, verejný CRUD a 3 Helm testy Succeeded. IMDSv2 required, root EBS encrypted, zhodné Project a Environment tagy. |
| Odstránenie AWS | Prázdny stav izolovaného testu | PASS: 13 zdrojov odstránených; stav prázdny, EC2 terminated, príslušné VPC a EBS nenájdené. |

Historický test 8. 12. 2026 (commit `5cceda5`, verzia 1.3.0) potvrdil nasadenie na EC2 v eu-north-1 a dostupnosť cez verejnú URL. Vrátený frontend i backend uviedli verziu 1.3.0, backend aj `databaseConnected: true`. Išlo o ručné nasadenie po štarte EC2. [Staršie meranie kontextu backendu](https://github.com/filipklein5/ONPK-Semestralka/blob/edea3606377571c72aedd72f666f723c06f826dd/README.md#L88-L101) je historický výsledok.


## Vzhľad a Docker kontext

Súbory `frontend/public/index.html` a `style.css` sú obsahovo identické s [predlohou školy, commit eb3a713](https://github.com/plectrum-engineering/fri-uniza-onpk/tree/eb3a713ea105e36f0a2993e2307ef55d7bb1446c). CSS nemá pravidlo pre preferovanú tmavú farebnú schému. Porovnanie zdrojov aj vizuálne porovnanie s predlohou prešli. Headless Chrome pri 1280 × 900 v svetlom a vynútenom tmavom režime vytvoril identické PNG (SHA-256 47ba3e6243df9738fa85f71b7ed97085c8ecd3108f8ea9878df0098fdbe3ab7f). Potvrdil aj zobrazenie hlášky Backend unreachable, verziu web 1.4.0 a neznámu verziu API pri nedostupnom backende.

Meranie 18. 12. 2026 na arm64 z čistého archivovaného zdroja a doinštalovaných node_modules. Príkaz `docker buildx build --platform linux/arm64 --load --no-cache --progress=plain ...` a `docker image inspect --format '{{.Size}}'`. Pre porovnanie bez ignore sa použil nový builder, aby prenos kontextu nebol skreslený inkrementálnym prenosom.

| Komponent | Prenesený kontext s ignore | Bez ignore | Veľkosť obrazu s ignore (B) | Bez ignore (B) |
|---|---:|---:|---:|---:|
| Backend | 40,05 kB | 40,05 kB | 145 674 450 | 145 674 449 |
| Frontend | 48,39 kB | 48,39 kB | 138 036 638 | 138 036 638 |

BuildKit pri aktuálnych Dockerfiles prenáša súbory potrebné explicitnými príkazmi COPY. Preto kontext aj veľkosť obrazu zostali prakticky rovnaké; ignore stále chráni pred neúmyselným zahrnutím lokálnych súborov pri zmene Dockerfile. Výsledok platí pre uvedené nástroje a konfiguráciu.


## Tekton CI/CD

Prvý test `tasklist-ci-cd-run-z26tt` odhalil nedostupnosť pôvodného digestu Buildah v Quay. Oba pipeline manifesty boli aktualizované na overenú nemennú referenciu Buildah 1.46.1 pre arm64 aj amd64. Opakovaný test prešiel.

| Výsledok | Hodnota |
|---|---|
| PipelineRun | tasklist-ci-cd-run-7777l |
| Zdrojový SHA | `40c316098538e749bf5ff7b8c36ac1a293e7d777` |
| Verzia | `1.4.0-ci.20261218` |
| Backend digest | `sha256:37aad9c54a70ceef92bfbee6bd74de3a14383db536967f9f86c4765b300acf49` |
| Frontend digest | `sha256:625fae3ca31122cb3a63a7e705d951fafc652f3810a61c3f6ccdfecde20f2fee` |

Tekton TaskRun `check-existing-tag` odmietol existujúci tag 1.4.0 (Succeeded=False); `check-available-tag` povolil neobsadený tag 99.99.99-onpk-verification (Succeeded=True).

AWS test na revízii ba491a1 odhalil chybu v shellovej expanzii argumentu overovacieho skriptu. Oprava cba9de1 bola nasadená aktualizáciou testovacieho stavu, ktorá nahradila EC2. Cloud-init skončil stavom done a jeho marker obsahoval presný SHA cba9de11374ebcec07bfba20c38536c450e0f0a2. Externý test aj interné Helm testy prešli. Nasadenie nevyžadovalo SSH; SSH bolo použité iba na overenie bootstrap markeru a stavu releasov.


## GitOps a Triggers

Prvý GitOps beh `tasklist-gitops-run-r87m4` (verzia 1.4.0-gitops.20261218) publikoval obrazy, zapísal commit `f2a234231998cbbdd723cd133c3fc9e118618ee9` a API overenie prešlo. Nasledujúca kontrola HelmRelease odhalila neúspešný frontend Helm test kvôli starej verzii počas výmeny podov. Testy webu a API boli upravené na nové spojenia pri každej požiadavke a dlhšiu obmedzenú sériu pokusov. GitOps pipeline teraz vyžaduje aj Ready a TestSuccess aktuálnej generácie všetkých troch HelmRelease. Práva pipeline zahŕňajú iba GET týchto troch HelmRelease.

Pri opakovanom builde sa počas súbehu Tekton, Flux a Triggers dočasne prerušila dostupnosť Kubernetes API. Pamäť izolovaného Minikube bola zvýšená z 3500 MiB na 5500 MiB, control plane aj controllery sa zotavili a rovnaký PipelineRun úspešne dokončil všetky kroky.

| Výsledok | Hodnota |
|---|---|
| PipelineRun | tasklist-gitops-run-88x4k |
| Zdrojový SHA | `b9d93621303c8ee7cd14e33fbeb3e9086fb80f85` |
| Verzia | `1.4.0-gitops.20261218.2` |
| Backend digest | `sha256:9abee8274bd3a485ac7dcd510eb13b7097847275ec43e3a70ff7c5cb17523d57` |
| Frontend digest | `sha256:a2c462f4faa334e2708a09bb9205677a58a4280c4e5aa7a501fc2784d7e7883c` |
| GitOps commit a Flux source revision | `50140e9512b8e2a7d82007e64b3e9371e29cbf78` |
| Verify | `OK: Flux releases ready and all Helm tests passed`; web a API uviedli verziu 1.4.0-gitops.20261218.2, databaseConnected=true. |

GitOps test použil dočasnú vetvu. Referenčné multiarch obrazy v main zostali na 1.4.0.

Lokálny EventListener bol testovaný cez port-forward a HMAC podpis. HTTP 202 môže znamenať aj odfiltrovaný event; rozhodujúci bol počet vytvorených PipelineRun. Správne podpísaný syntetický event vytvoril práve jeden beh, ktorý následne očakávane zlyhal pri clone neexistujúceho testovacieho tagu. Neplatný podpis, bežný push, cudzí repozitár, odstránenie tagu aj nepodporované tagy vrátane v01.2.3 a v1.2.3-.. vytvorili nula behov. Skutočné HTTPS doručenie z GitHubu zatiaľ nebolo vykonané; postup je v [RUNBOOK.md](RUNBOOK.md).

Po overení boli odstránené izolované AWS zdroje, dočasný Minikube profil, dočasná GitOps vetva a zápisový deploy key. Lokálne testovacie kontajnery, meracie obrazy a buildery boli odstránené. Publikované testovacie Docker Hub tagy slúžia ako dôkaz vykonaných buildov.
