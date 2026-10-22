# tasklist-backend

Helm chart pre backend aplikácie TaskList (Node.js + Express, REST API, dáta ukladá do MongoDB). Service je vždy ClusterIP, takže backend je vidieť iba vnútri klastra.

## Inštalácia

`MONGO_URL` obsahuje heslo, preto ho nedávam do `values.yaml` ani do gitu. Zadá sa až pri nasadení, chart z neho vytvorí Secret a backend si ho berie cez `secretKeyRef`:

```bash
helm upgrade --install tasklist-backend ./charts/tasklist-backend -n tasklist \
  --set image.tag=1.0.0 \
  --set mongo.url="mongodb://root:${MONGO_PASSWORD}@tasklist-mongodb:27017/?authSource=admin"
```

Keď `mongo.url` nezadám, chart sa nevyrenderuje (`required`).

## Parametre

| Parameter | Čo to je | Default |
|---|---|---|
| replicaCount | koľko replík sa spustí | 2 |
| image.repository | image na Docker Hube | filipklein5/tasklist-backend |
| image.tag | semver tag image, ide aj do `APP_VERSION` | 1.0.0 |
| image.pullPolicy | kedy sa image sťahuje | IfNotPresent |
| config.port | `PORT` | 8080 |
| config.mongoDb | `MONGO_DB` | todos |
| mongo.url | `MONGO_URL` (s heslom), ide do Secretu. V gite musí byť prázdne | "" |
| service.port | port Service (typ je vždy ClusterIP) | 8080 |
| resources | requests a limits | pozri values.yaml |
| livenessProbe, readinessProbe | sondy na `/healthz` | pozri values.yaml |

`INSTANCE_NAME` sa berie z mena podu, preto sa v pätičke stránky mení pri rôznych replikách. Backend nemá `/readyz`, iba `/healthz`, preto ho používajú obe sondy.
