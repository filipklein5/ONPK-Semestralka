# TaskList

- `backend/` a `frontend/` obsahujú aplikáciu a Docker build kontexty. Aplikácia číta runtime konfiguráciu z environment premenných.
- `charts/` obsahuje tri samostatné Helm charty. `deploy/` obsahuje profily a referenčné obrazy. `scripts/` pripravuje konfiguráciu a nasadenie. `terraform/` spravuje EC2 s Minikube. `tekton/` a `flux/` obsahujú voliteľné CI/CD a GitOps.
- Pri štrukturálnom skúmaní použi skill `codebase-memory`, ak je nainštalovaný. Helm šablóny over aj priamo a cez render.
- Zachovaj názvy objektov a deployment selektory. Env label patrí do metadát, mimo selektorov. Každý release má jedného správcu, Helm alebo Flux.
- Citlivé údaje čítaj iba podľa potreby. Neukladaj ich do profilov, Terraform state, Gitu ani výstupov. Pri aktualizácii zachovaj Mongo prihlasovacie údaje a zdokumentuj pôsobenie `emptyDir`.
- Pri zmene `values.yaml` aktualizuj JSON schému, README chartu aj relevantné NOTES. Pri zmene portu alebo nasadenia over Helm, Tekton aj Flux konfiguráciu.
- Pred odovzdaním spusti `helm lint charts/tasklist-frontend`, `helm lint charts/tasklist-backend`, `helm lint charts/tasklist-mongodb`, `terraform -chdir=terraform fmt -check` a `terraform -chdir=terraform validate`. Renderuj obidva profily a pri dostupnom klastri over `/version`, `/api/info` a CRUD cez frontend.
