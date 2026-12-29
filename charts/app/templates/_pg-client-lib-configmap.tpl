{{- define "app-lib.pg-client-lib-configmap" -}}
{{/*
   The snippet both backup CronJobs source (files/pg-client-lib.sh, tested by
   tests/scripts/pg-client-lib.bats): the credentials from files, and a libpq password file. Same gates.
*/}}
{{- if and .Values.postgresql.enabled .Values.postgresql.backup.enabled }}
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ include "app-lib.fullname" . }}-pg-client-lib
  namespace: {{ include "app-lib.dbNamespace" . }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    app.kubernetes.io/component: backup
data:
  pg-client-lib.sh: {{ include "app-lib.file" (dict "root" . "path" "files/pg-client-lib.sh") | quote }}
{{- end }}
{{- end -}}
