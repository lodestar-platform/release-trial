{{- define "app-lib.services" -}}
apiVersion: v1
kind: Service
metadata:
  name: {{ include "app-lib.fullname" . }}-backend
  namespace: {{ .Release.Namespace }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    app.kubernetes.io/component: backend
  annotations:
    checkov.io/skip1: CKV_K8S_21=The namespace comes from the release (helm --namespace), not from the file
  {{- if .Values.monitoring.scrapeAnnotations }}
    prometheus.io/scrape: "true"
    prometheus.io/port: {{ include "app-lib.metricsPort" . | quote }}
    prometheus.io/path: "/metrics"
  {{- end }}
spec:
  type: ClusterIP
  ports:
    - name: http
      port: {{ include "app-lib.backendPort" . }}
      targetPort: http
      protocol: TCP
    - name: metrics
      port: {{ include "app-lib.metricsPort" . }}
      targetPort: metrics
      protocol: TCP
  selector:
{{- include "app-lib.selectorLabels" . | nindent 4 }}
    app.kubernetes.io/component: backend
{{- if include "app-lib.frontendEnabled" . }}
---
apiVersion: v1
kind: Service
metadata:
  name: {{ include "app-lib.fullname" . }}-frontend
  namespace: {{ .Release.Namespace }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    app.kubernetes.io/component: frontend
  annotations:
    checkov.io/skip1: CKV_K8S_21=The namespace comes from the release (helm --namespace), not from the file
spec:
  type: ClusterIP
  ports:
    - name: http
      port: {{ include "app-lib.frontendPort" . }}
      targetPort: http
      protocol: TCP
  selector:
{{- include "app-lib.selectorLabels" . | nindent 4 }}
    app.kubernetes.io/component: frontend
{{- end }}
---
{{/* Internal Postgres headless-ish Service in the db namespace (for the StatefulSet). */}}
{{- if .Values.postgresql.enabled }}
apiVersion: v1
kind: Service
metadata:
  name: {{ include "app-lib.fullname" . }}-postgresql
  namespace: {{ include "app-lib.dbNamespace" . }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    app.kubernetes.io/component: postgresql
spec:
  type: ClusterIP
  clusterIP: None        # headless — StatefulSet needs stable, per-pod network IDs (C-L6)
  ports:
    - name: postgres
      port: {{ include "app-lib.dbPort" . }}
      targetPort: {{ include "app-lib.dbPort" . }}
      protocol: TCP
  selector:
{{- include "app-lib.selectorLabels" . | nindent 4 }}
    app.kubernetes.io/component: postgresql
{{- end }}
{{- end -}}
