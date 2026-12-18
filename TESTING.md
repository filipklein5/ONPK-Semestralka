# Overenie TaskList

Vydanie aplikačných obrazov 1.4.0 bolo vytvorené 18. 12. 2026 zo zdrojového commitu `c530b6d`. Skript `scripts/publish-images.sh HEAD 1.4.0 filipklein5` publikoval oba OCI indexy a overil platformy linux/amd64 a linux/arm64.

| Obraz | Digest OCI indexu |
|---|---|
| tasklist-backend:1.4.0 | `sha256:b32440407bf60a5df103d66b025fe7a91c95a8b5a5355347ff84b7ceb458f045` |
| tasklist-frontend:1.4.0 | `sha256:6a4d5deb46ec76f8803380301c80b4dd1a4f16d9a5d16c0c4e4ad23f4b94a716` |

| Scenár | Príkaz alebo kritérium | Výsledok 18. 12. 2026 |
|---|---|---|
| Helm validácia | `scripts/test-helm-validation.sh` | Lint a render 3 chartov × 2 profily; 38 negatívnych prípadov odmietnutých. |
| Serverová validácia | `helm template ... -f deploy/<profil>/<komponent>.yaml \| kubectl apply --dry-run=server -f -` | Všetkých 6 kombinácií úspešných na dočasnom Minikube v1.34.3. |
| Terraform | `terraform -chdir=terraform validate` | Úspešná validácia. |
| Samostatný frontend | Web, verzia, stav nedostupného API | Čaká na overenie. |
| Samostatný backend | `/api/info` bez DB | Čaká na overenie. |
| Čistý lokálny klaster | Všetky releasy a Helm testy | Čaká na overenie. |
| CRUD a viac replík | `scripts/verify-deployment.sh` | Čaká na overenie. |
| Výpadok a návrat DB | Stabilný backend, obnovené čítanie | Čaká na overenie. |
| Helm upgrade | Secret zachová prihlasovacie údaje | Čaká na overenie. |
| Tekton CI/CD | Nový tag, úspech Helm testov, verzie a digesty | Čaká na overenie. |
| GitHub webhook a Flux | Skutočný tag push, následný Flux reconcile | Čaká na schválený test. |
| AWS z čistého stavu | Verejná URL, bez ručného SSH | Čaká na overenie. |
| Odstránenie AWS | Prázdny stav izolovaného testu | Čaká na overenie. |

Historický test 8. 12. 2026 (commit `5cceda5`, verzia 1.3.0) potvrdil nasadenie na EC2 v eu-north-1 a dostupnosť cez verejnú URL. Vrátený frontend i backend uviedli verziu 1.3.0, backend aj `databaseConnected: true`. Išlo o ručné nasadenie po štarte EC2. [Staršie meranie kontextu backendu](https://github.com/filipklein5/ONPK-Semestralka/blob/edea3606377571c72aedd72f666f723c06f826dd/README.md#L88-L101) je historický výsledok.
