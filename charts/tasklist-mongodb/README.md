# tasklist-mongodb

Jedna inštancia MongoDB s internou Service a úložiskom `emptyDir`. Nahradenie podu vymaže dáta. Pre export a obnovu použite [runbook](../../RUNBOOK.md).

```bash
helm upgrade --install tasklist-mongodb ./charts/tasklist-mongodb -n tasklist --create-namespace
```

Chart pri prvom nasadení vytvorí Secret `tasklist-mongodb`. Používa ho MongoDB aj backend. Pri upgrade chart načíta existujúce meno a heslo z klastra. Ak existujúcej inštalácii chýba Secret, obnovte ho zo zálohy. Lokálny `helm template` vykresľuje jednorazové skúšobné hodnoty bez prístupu ku klastra.

## Parametre

| Parameter | Predvolená hodnota | Význam |
|---|---|---|
| `environment` | `local` | Označenie prostredia. Povolené je local alebo aws. |
| `image.repository` | `mongo` | Repozitár kontajnerového obrazu. |
| `image.tag` | `7` | Povolený tag MongoDB 7. |
| `image.digest` | `""` | Voliteľný digest OCI indexu alebo manifestu vo formáte sha256:… . |
| `image.pullPolicy` | `IfNotPresent` | Politika sťahovania obrazu. Podporované sú IfNotPresent, Always a Never. |
| `auth.rootUsername` | `""` | Prázdna hodnota vygeneruje meno. Pri prvom nasadení možno zadať 1–32 znakov A–Z, a–z, 0–9, podčiarkovník a pomlčku. |
| `auth.rootPassword` | `""` | Prázdna hodnota vygeneruje silné heslo. Voliteľné prvotné heslo môže obsahovať písmená, číslice a znaky . _ ~ -. |
| `service.port` | `27017` | Port internej Service. Hodnota sa použije v generovanom Mongo URI. |
| `resources.requests.cpu` | `100m` | CPU požiadavka. |
| `resources.requests.memory` | `256Mi` | Pamäťová požiadavka. |
| `resources.limits.cpu` | `500m` | CPU limit. |
| `resources.limits.memory` | `1Gi` | Pamäťový limit. |
| `startupProbe.tcpSocket.port` | `mongodb` | Pomenovaný TCP port. |
| `startupProbe.periodSeconds` | `5` | Interval v sekundách. |
| `startupProbe.failureThreshold` | `36` | Počet neúspešných pokusov pred reštartom. |
| `livenessProbe.tcpSocket.port` | `mongodb` | Pomenovaný port kontajnera pre TCP sondu. |
| `livenessProbe.initialDelaySeconds` | `30` | Oneskorenie prvej sondy v sekundách. |
| `livenessProbe.periodSeconds` | `10` | Interval sondy v sekundách. |
| `readinessProbe.exec.command` | `sh -ec ... mongosh ... ping` | MongoDB ping na IP podu. Presný príkaz je vo values.yaml. |
| `readinessProbe.initialDelaySeconds` | `10` | Oneskorenie prvej sondy v sekundách. |
| `readinessProbe.periodSeconds` | `10` | Interval sondy v sekundách. |
| `readinessProbe.timeoutSeconds` | `5` | Časový limit vykonania ping. |

Porty môžu byť celé čísla od 1 do 65535.
Pri upgrade majú údaje v existujúcom Secrete prednosť pred prvotnými hodnotami `auth`.

Schéma `values.schema.json` kontroluje povinné hodnoty resources, podporované formy množstiev CPU/pamäte, typy portov, digest a parametre sond. Neznáme štruktúrované kľúče sú odmietnuté. Sondy podporujú HTTP, TCP alebo exec konfiguráciu, kladné intervaly a timeout a nezáporné oneskorenie. Pri zmene typu sondy odstráňte pôvodný handler nastavením na null. Kontrolu všetkých chartov spustíte z koreňa repozitára cez `./scripts/test-helm-validation.sh`.

## Helm test

Po nasadení MongoDB spustite test z terminálu.

```bash
helm test tasklist-mongodb -n tasklist --timeout 3m
```

Očakávaný výsledok je `Succeeded`. Test použije klienta `mongosh` z MongoDB obrazu chartu. Cez internú Service overí autentifikovanú reláciu v databáze `admin` a vykoná `ping`. Prihlasovacie údaje načíta z existujúceho Secretu. Test nevypisuje ich hodnoty a nemení databázové záznamy.

Pri zlyhaní použite `kubectl -n tasklist logs pod/tasklist-mongodb-test` a `kubectl -n tasklist describe pod/tasklist-mongodb-test`. Overte port Service, pripravenosť MongoDB podu a existenciu požadovaných kľúčov cez `kubectl -n tasklist describe secret tasklist-mongodb`.
