{{- define "app-lib.externalsecret" -}}
{{/*
   Optional ExternalSecret (External Secrets Operator), on in dev, qa and prod: syncs the app
   Secret from the environment's secret store, by default Google Secret Manager through a namespaced
   SecretStore with Workload Identity (wiki/gke-cluster-setup.md, External Secrets). The store is the
   platform's; the chart ships none. One of three exclusive secret sources (secrets.existingSecret,
   the chart Secret, this): secret.yaml does not render with it, and validate-values.yaml fails the
   render when two are set. The operator creates the Secret under app-lib.secretName, the name the
   backend and the migration Job read.
   With the in-cluster PostgreSQL and no postgresql.existingSecret, a second ExternalSecret in the
   database namespace syncs the same DB_PASSWORD remote key for the server and the backup jobs
   (app-lib.pgPasswordRef), from a store of the same name there: one value for the app and the database.
   Each remote key is remoteKeyTemplate with {key} replaced, so switching the store is a values change.
*/}}
{{- if .Values.secrets.externalSecret.enabled }}
{{- $es := .Values.secrets.externalSecret }}
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: {{ include "app-lib.fullname" . }}-secret
  namespace: {{ .Release.Namespace }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    app.kubernetes.io/component: secret
spec:
  secretStoreRef:
    name: {{ $es.secretStoreRef.name }}
    kind: {{ $es.secretStoreRef.kind }}
  refreshInterval: {{ $es.refreshInterval }}
  target:
    name: {{ include "app-lib.secretName" . }}
    creationPolicy: Owner
  data:
  {{- range $key, $name := $es.keys }}
  {{- /* "" and null switch a key off: a default of the library cannot be removed from a project's values.yaml. */}}
  {{- if $name }}
    - secretKey: {{ $key }}
      remoteRef:
        {{- include "app-lib.remoteRef" (list $es $name) | nindent 8 }}
  {{- end }}
  {{- end }}
{{- if and .Values.postgresql.enabled (not .Values.postgresql.existingSecret) }}
---
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: {{ include "app-lib.fullname" . }}-db-password
  namespace: {{ include "app-lib.dbNamespace" . }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    app.kubernetes.io/component: postgresql
spec:
  secretStoreRef:
    name: {{ $es.secretStoreRef.name }}
    kind: {{ $es.secretStoreRef.kind }}
  refreshInterval: {{ $es.refreshInterval }}
  target:
    name: {{ include "app-lib.fullname" . }}-db-password
    creationPolicy: Owner
  data:
    - secretKey: password
      remoteRef:
        {{- include "app-lib.remoteRef" (list $es (get $es.keys "DB_PASSWORD")) | nindent 8 }}
{{- end }}
{{- end }}
{{- end -}}
