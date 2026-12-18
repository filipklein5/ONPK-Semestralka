# tasklist-frontend

Webové UI a proxy pre požiadavky pod `/api`. V Minikube je predvolený NodePort. Na AWS používa profil `ClusterIP` a Ingress cez Traefik.

```bash
helm upgrade --install tasklist-frontend ./charts/tasklist-frontend -n tasklist
# Ukážka zmeny pre klaster s dostupným Traefik controllerom
helm upgrade --install tasklist-frontend ./charts/tasklist-frontend -n tasklist \
  --set service.type=ClusterIP --set ingress.enabled=true
```

## Parametre

| Parameter | Predvolená hodnota | Význam |
|---|---|---|
| `environment` | `local` | Označenie prostredia. Povolené je local alebo aws. |
| `replicaCount` | `2` | Počet replík. Minimum je 1. |
| `image.repository` | `filipklein5/tasklist-frontend` | Repozitár kontajnerového obrazu. |
| `image.tag` | `1.4.0` | SemVer tag bez prefixu v. Určuje aj APP_VERSION. Použite nový tag pri novom builde. |
| `image.digest` | `""` | Voliteľný digest OCI indexu alebo manifestu vo formáte sha256:… . |
| `image.pullPolicy` | `IfNotPresent` | Politika sťahovania obrazu. Podporované sú IfNotPresent, Always a Never. |
| `config.port` | `3000` | Premenná PORT v kontajneri. |
| `config.backendUrl` | `http://tasklist-backend:8080` | BACKEND_URL pre serverové proxy. Podporuje http a https. |
| `service.type` | `NodePort` | Podporované typy sú ClusterIP, NodePort a LoadBalancer. |
| `service.port` | `3000` | Port Kubernetes Service, na ktorý smeruje aj Ingress. |
| `service.nodePort` | `""` | Pevný NodePort 30000–32767 pre typ NodePort. Prázdny nastaví automatický port. |
| `ingress.enabled` | `false` | Pridá Kubernetes Ingress s cestou /. |
| `ingress.className` | `traefik` | Meno existujúcej IngressClass. |
| `ingress.host` | `""` | Voliteľný DNS hostname. Prázdna hodnota umožní prístup cez IP. |
| `resources.requests.cpu` | `50m` | CPU požiadavka. |
| `resources.requests.memory` | `64Mi` | Pamäťová požiadavka. |
| `resources.limits.cpu` | `250m` | CPU limit. |
| `resources.limits.memory` | `128Mi` | Pamäťový limit. |
| `startupProbe.httpGet.path` | `/healthz` | HTTP endpoint pri štarte aplikácie. |
| `startupProbe.httpGet.port` | `http` | Pomenovaný port kontajnera. |
| `startupProbe.periodSeconds` | `5` | Interval v sekundách. |
| `startupProbe.failureThreshold` | `24` | Počet neúspešných pokusov pred reštartom. |
| `livenessProbe.httpGet.path` | `/healthz` | HTTP endpoint sondy. |
| `livenessProbe.httpGet.port` | `http` | Pomenovaný port kontajnera pre HTTP sondu. |
| `livenessProbe.initialDelaySeconds` | `5` | Oneskorenie prvej sondy v sekundách. |
| `livenessProbe.periodSeconds` | `10` | Interval sondy v sekundách. |
| `readinessProbe.httpGet.path` | `/healthz` | HTTP endpoint sondy. |
| `readinessProbe.httpGet.port` | `http` | Pomenovaný port kontajnera pre HTTP sondu. |
| `readinessProbe.initialDelaySeconds` | `3` | Oneskorenie prvej sondy v sekundách. |
| `readinessProbe.periodSeconds` | `5` | Interval sondy v sekundách. |

Porty môžu byť celé čísla od 1 do 65535.
Na AWS nastavuje Ingress profil. Prístup cez port-forward funguje pri každom type Service.

Schéma `values.schema.json` kontroluje povinné hodnoty resources, podporované formy množstiev CPU/pamäte, typy portov, digest a parametre sond. Neznáme štruktúrované kľúče sú odmietnuté. Sondy podporujú HTTP, TCP alebo exec konfiguráciu, kladné intervaly a timeout a nezáporné oneskorenie. Pri zmene typu sondy odstráňte pôvodný handler nastavením na null. Kontrolu všetkých chartov spustíte z koreňa repozitára cez `./scripts/test-helm-validation.sh`.

## Helm test

Po nasadení frontendu, backendu a MongoDB spustite test z terminálu.

```bash
helm test tasklist-frontend -n tasklist --timeout 3m
```

Očakávaný výsledok je `Succeeded`. Test volá internú frontend Service. Overí verziu cez `/version` a cez proxy `/api/info` overí, že backend vracia verziu, identifikátor inštancie a `databaseConnected: true`. Test funguje v oboch profiloch. Prístup cez verejný Ingress sa overuje samostatne.

Pri zlyhaní použite `kubectl -n tasklist logs pod/tasklist-frontend-test` a `kubectl -n tasklist describe pod/tasklist-frontend-test`. Pri chybe proxy skontrolujte `config.backendUrl`, backend Service a jeho endpointy.
