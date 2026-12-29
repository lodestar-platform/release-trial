{{- define "app-lib.pg-backup-verify-configmap" -}}
{{/*
   The weekly restore check's script (files/pg-backup-verify.sh, tested by
   tests/scripts/pg-backup-verify.bats), mounted by the verify CronJob. Same gates.
*/}}
{{- if and .Values.postgresql.enabled .Values.postgresql.backup.enabled }}
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ include "app-lib.fullname" . }}-pg-backup-verify
  namespace: {{ include "app-lib.dbNamespace" . }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    app.kubernetes.io/component: backup-verification
data:
  pg-backup-verify.sh: {{ include "app-lib.file" (dict "root" . "path" "files/pg-backup-verify.sh") | quote }}
{{- end }}
{{- end -}}
