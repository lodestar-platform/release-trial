{{- define "app-lib.gmp-rules" -}}
{{/*
   Rules: the app alert rules for Google Managed Prometheus (monitoring.flavour gmp): the backend's
   own metrics (app-lib.alertGroupsApp). A namespaced Rules object evaluates only series of its own
   namespace, so the kube_* and cAdvisor groups are in the ClusterRules (gmp-cluster-rules.yaml).
   Pluggable (off by default); requires the managed collection's CRDs (monitoring.googleapis.com/v1).
*/}}
{{- if and .Values.monitoring.prometheusRule (eq .Values.monitoring.flavour "gmp") }}
apiVersion: monitoring.googleapis.com/v1
kind: Rules
metadata:
  name: {{ include "app-lib.fullname" . }}-alerts
  namespace: {{ .Release.Namespace }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
spec:
  groups:
{{- include "app-lib.alertGroupsApp" . | nindent 4 }}
{{- end }}
{{- end -}}
