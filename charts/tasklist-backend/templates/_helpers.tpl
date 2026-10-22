{{/*
Selector labels (nemenne po vytvoreni Deploymentu).
*/}}
{{- define "tasklist-backend.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Spolocne labels.
*/}}
{{- define "tasklist-backend.labels" -}}
{{ include "tasklist-backend.selectorLabels" . }}
app.kubernetes.io/version: {{ .Values.image.tag | quote }}
app.kubernetes.io/component: backend
app.kubernetes.io/part-of: tasklist
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}
