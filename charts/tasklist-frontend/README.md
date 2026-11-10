# tasklist-frontend

Helm chart pre frontend aplikácie TaskList (Node.js + Express). Ukazuje statickú stránku a všetko, čo príde na `/api`, posiela na backend. Zvonku klastra je dostupný iba frontend.

## Inštalácia

```bash
helm upgrade --install tasklist-frontend ./charts/tasklist-frontend -n tasklist --set image.tag=1.0.0
```

Backend má bežať v tom istom namespace pod menom `tasklist-backend`. Keď nebeží, frontend sa aj tak spustí, len v stavovom riadku napíše, že backend nie je dostupný.

## Parametre

| Parameter | Čo to je | Default |
|---|---|---|
| replicaCount | koľko replík sa spustí | 2 |
| image.repository | image na Docker Hube | filipklein5/tasklist-frontend |
| image.tag | semver tag image, ide aj do `APP_VERSION` | 1.0.0 |
| image.pullPolicy | kedy sa image sťahuje | IfNotPresent |
| config.port | `PORT` | 3000 |
| config.backendUrl | `BACKEND_URL`, kam sa preposielajú požiadavky na `/api` | http://tasklist-backend:8080 |
| service.type | ClusterIP, NodePort alebo LoadBalancer | NodePort |
| service.port | port Service | 3000 |
| service.nodePort | pevný NodePort (30000-32767), len pre typ NodePort; prázdny = Kubernetes vyberie náhodný | "" |
| resources | requests a limits | pozri values.yaml |
| livenessProbe, readinessProbe | sondy na `/healthz` | pozri values.yaml |

Typ Service je v hodnotách a nie v šablóne, aby sa ten istý chart dal použiť v minikube (NodePort), na EC2 (NodePort) aj v EKS (`--set service.type=LoadBalancer`) bez úpravy šablón.
