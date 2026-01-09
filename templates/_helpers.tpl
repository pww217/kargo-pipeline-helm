{{/*
Expand the name of the chart.
*/}}
{{- define "kargo-pipeline.name" -}}
kargo-{{- default .Release.Name .Values.nameOverride | trunc 57 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "kargo-pipeline.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "kargo-pipeline.labels" -}}
helm.sh/chart: {{ include "kargo-pipeline.chart" . }}
{{- if .Values.owner }}
app.kubernetes.io/owner: {{ .Values.owner }}
{{- end }}
{{ include "kargo-pipeline.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "kargo-pipeline.selectorLabels" -}}
app.kubernetes.io/name: {{ include "kargo-pipeline.name" . }}
app.kubernetes.io/part-of: {{ .Release.Name }}
{{- end }}
