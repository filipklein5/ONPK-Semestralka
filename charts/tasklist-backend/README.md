# tasklist-backend

REST API pre úlohy. Pri bežnom nasadení potrebuje MongoDB chart v tom istom namespace. Backend načíta `MONGO_URL` z Kubernetes Secretu. `INSTANCE_NAME` pochádza z názvu podu.

```bash
helm upgrade --install tasklist-backend ./charts/tasklist-backend -n tasklist
```

Pre externú databázu vytvorte vlastný Secret s kľúčom `MONGO_URL` a zadajte jeho meno cez `--set mongo.existingSecret=my-mongo`. Podporovaný je aj explicitný `mongo.url`, ktorý chart uloží do vlastného Secretu. Citlivú hodnotu spravujte mimo Gitu. Pri zmene URI v externom Secrete obnovte backend pody.

## Parametre

| Parameter | Predvolená hodnota | Význam |
|---|---|---|
| `environment` | `local` | Označenie prostredia. Povolené je local alebo aws. |
| `replicaCount` | `2` | Počet replík. Minimum je 1. |
| `image.repository` | `filipklein5/tasklist-backend` | Repozitár kontajnerového obrazu. |
| `image.tag` | `1.3.0` | SemVer tag bez prefixu v. Určuje aj APP_VERSION. Použite nový tag pri novom builde. |
| `image.digest` | `""` | Voliteľný digest OCI indexu alebo manifestu vo formáte sha256:… . |
| `image.pullPolicy` | `IfNotPresent` | Politika sťahovania obrazu. Podporované sú IfNotPresent, Always a Never. |
| `config.port` | `8080` | Premenná PORT v kontajneri. |
| `config.mongoDb` | `todos` | Premenná MONGO_DB. Povolené sú písmená, číslice, podčiarkovník a pomlčka, najviac 63 znakov. |
| `mongo.existingSecret` | `tasklist-mongodb` | Meno Secretu s kľúčom MONGO_URL. |
| `mongo.servicePort` | `27017` | Port Mongo Service. Pri zmene sa obnovia backend pody. |
| `mongo.url` | `""` | Voliteľné mongodb:// alebo mongodb+srv:// URI s prednosťou pred existujúcim Secretom. Zadávajte mimo Gitu. |
| `service.port` | `8080` | Port internej Service typu ClusterIP. |
| `resources.requests.cpu` | `100m` | CPU požiadavka. |
| `resources.requests.memory` | `128Mi` | Pamäťová požiadavka. |
| `resources.limits.cpu` | `500m` | CPU limit. |
| `resources.limits.memory` | `256Mi` | Pamäťový limit. |
| `livenessProbe.httpGet.path` | `/healthz` | HTTP endpoint sondy. |
| `livenessProbe.httpGet.port` | `http` | Pomenovaný port kontajnera pre HTTP sondu. |
| `livenessProbe.initialDelaySeconds` | `10` | Oneskorenie prvej sondy v sekundách. |
| `livenessProbe.periodSeconds` | `10` | Interval sondy v sekundách. |
| `readinessProbe.httpGet.path` | `/healthz` | HTTP endpoint sondy. |
| `readinessProbe.httpGet.port` | `http` | Pomenovaný port kontajnera pre HTTP sondu. |
| `readinessProbe.initialDelaySeconds` | `5` | Oneskorenie prvej sondy v sekundách. |
| `readinessProbe.periodSeconds` | `5` | Interval sondy v sekundách. |

Porty môžu byť celé čísla od 1 do 65535.
Obe sondy overujú HTTP proces. Pripojenie k MongoDB overte cez `/api/info` a `databaseConnected`.

## Helm test

Po nasadení MongoDB a backendu spustite test z terminálu.

```bash
helm test tasklist-backend -n tasklist --timeout 3m
```

Očakávaný výsledok je `Succeeded`. Test volá internú backend Service a overí `/healthz` so stavom `ok`, verziu z tagu obrazu a `databaseConnected: true` v `/api/info`. Čítanie cez `/api/todos` potvrdí, že backend vie v čase testu načítať dáta z MongoDB. Odpoveď s úlohami sa nevypisuje.

Pri zlyhaní použite `kubectl -n tasklist logs pod/tasklist-backend-test` a `kubectl -n tasklist describe pod/tasklist-backend-test`. Pri chybe pripojenia najprv spustite MongoDB Helm test a skontrolujte referenciu na Secret v backende.
