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
| `image.tag` | `7` | Tag obrazu okrem latest. |
| `image.digest` | `""` | Voliteľný digest OCI indexu alebo manifestu vo formáte sha256:… . |
| `image.pullPolicy` | `IfNotPresent` | Politika sťahovania obrazu. Podporované sú IfNotPresent, Always a Never. |
| `auth.rootUsername` | `""` | Prázdna hodnota vygeneruje meno. Pri prvom nasadení možno zadať 1–32 znakov A–Z, a–z, 0–9, podčiarkovník a pomlčku. |
| `auth.rootPassword` | `""` | Prázdna hodnota vygeneruje silné heslo. Voliteľné prvotné heslo môže obsahovať písmená, číslice a znaky . _ ~ -. |
| `service.port` | `27017` | Port internej Service. Hodnota sa použije v generovanom Mongo URI. |
| `resources.requests.cpu` | `100m` | CPU požiadavka. |
| `resources.requests.memory` | `256Mi` | Pamäťová požiadavka. |
| `resources.limits.cpu` | `500m` | CPU limit. |
| `resources.limits.memory` | `1Gi` | Pamäťový limit. |
| `livenessProbe.tcpSocket.port` | `mongodb` | Pomenovaný port kontajnera pre TCP sondu. |
| `livenessProbe.initialDelaySeconds` | `30` | Oneskorenie prvej sondy v sekundách. |
| `livenessProbe.periodSeconds` | `10` | Interval sondy v sekundách. |
| `readinessProbe.tcpSocket.port` | `mongodb` | Pomenovaný port kontajnera pre TCP sondu. |
| `readinessProbe.initialDelaySeconds` | `10` | Oneskorenie prvej sondy v sekundách. |
| `readinessProbe.periodSeconds` | `5` | Interval sondy v sekundách. |

Porty môžu byť celé čísla od 1 do 65535.
Pri upgrade majú údaje v existujúcom Secrete prednosť pred prvotnými hodnotami `auth`.

## Helm test

Po nasadení MongoDB spustite test z terminálu.

```bash
helm test tasklist-mongodb -n tasklist --timeout 3m
```

Očakávaný výsledok je `Succeeded`. Test použije klienta `mongosh` z MongoDB obrazu chartu. Cez internú Service overí autentifikovanú reláciu v databáze `admin` a vykoná `ping`. Prihlasovacie údaje načíta z existujúceho Secretu. Test nevypisuje ich hodnoty a nemení databázové záznamy.

Pri zlyhaní použite `kubectl -n tasklist logs pod/tasklist-mongodb-test` a `kubectl -n tasklist describe pod/tasklist-mongodb-test`. Overte port Service, pripravenosť MongoDB podu a existenciu požadovaných kľúčov cez `kubectl -n tasklist describe secret tasklist-mongodb`.
