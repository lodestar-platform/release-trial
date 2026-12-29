{{- define "app-lib.prometheusrule" -}}
{{/*
   PrometheusRule: the alert rules for the Prometheus Operator (monitoring.flavour
   prometheus-operator). Pluggable (off by default); requires the Prometheus Operator CRDs.
   The groups are app-lib.alertGroupsCluster and app-lib.alertGroupsApp, shared with the Google
   Managed Prometheus flavour (which splits them across Rules and ClusterRules).
*/}}
{{- if and .Values.monitoring.prometheusRule (eq .Values.monitoring.flavour "prometheus-operator") }}
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: {{ include "app-lib.fullname" . }}-alerts
  namespace: {{ .Release.Namespace }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    release: {{ .Values.monitoring.prometheusRelease }}
spec:
  groups:
{{- include "app-lib.alertGroupsCluster" . | nindent 4 }}
{{- include "app-lib.alertGroupsApp" . | nindent 4 }}
{{- end }}
{{- end -}}
