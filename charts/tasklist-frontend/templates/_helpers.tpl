{{/*
Selector labels (nemenne po vytvoreni Deploymentu).
*/}}
{{- define "tasklist-frontend.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Spolocne labels.
*/}}
{{- define "tasklist-frontend.labels" -}}
{{ include "tasklist-frontend.selectorLabels" . }}
app.kubernetes.io/version: {{ .Values.image.tag | quote }}
app.kubernetes.io/component: frontend
app.kubernetes.io/part-of: tasklist
tasklist.onpk/environment: {{ .Values.environment | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}
