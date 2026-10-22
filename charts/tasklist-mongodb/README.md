# tasklist-mongodb

Helm chart pre databázu. Používa oficiálny image `mongo:7` bez úprav, beží jedna inštancia a Service je ClusterIP, takže zvonku klastra sa na ňu nedá dostať.

## Inštalácia

```bash
helm upgrade --install tasklist-mongodb ./charts/tasklist-mongodb -n tasklist --create-namespace \
  --set auth.rootPassword="${MONGO_PASSWORD}"
```

Chart si vytvorí Secret `tasklist-mongodb` s `MONGO_INITDB_ROOT_USERNAME` a `MONGO_INITDB_ROOT_PASSWORD` a ten pripojí do kontajnera. Heslo sa zadáva ako hodnota pri nasadení (`required`, nikdy v gite). Nechávam ho zámerne na volajúcom a negenerujem ho v chart-e: pri každom `helm upgrade` by sa vygenerovalo nové, kým databáza by si ponechala pôvodné a backend by sa prestal pripájať (`databaseConnected: false`).

## Úložisko

Dáta sú v `emptyDir`, po reštarte podu zmiznú. Je to zjednodušenie podľa zadania. Deployment má jednu repliku a stratégiu `Recreate` (dve repliky by mali každá vlastnú prázdnu databázu).

## Parametre

| Parameter | Čo to je | Default |
|---|---|---|
| image.repository | oficiálny image | mongo |
| image.tag | tag image | "7" |
| image.pullPolicy | kedy sa image sťahuje | IfNotPresent |
| auth.rootUsername | meno admin používateľa | root |
| auth.rootPassword | heslo, povinné, nedávať do gitu | "" |
| service.port | port Service (typ je vždy ClusterIP) | 27017 |
| resources | requests a limits | pozri values.yaml |
| livenessProbe, readinessProbe | TCP sondy na port 27017 | pozri values.yaml |
