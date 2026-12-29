{{- define "app-lib.pg-backup-cronjob" -}}
{{/*
   Daily PostgreSQL backup CronJob (+ PVC). Gated by postgresql.enabled. Runs in the
   db namespace, so DB_HOST is the short in-namespace Service DNS name.
*/}}
{{- if and .Values.postgresql.enabled .Values.postgresql.backup.enabled }}
apiVersion: batch/v1
kind: CronJob
metadata:
  name: {{ include "app-lib.backupCronJobName" . }}
  namespace: {{ include "app-lib.dbNamespace" . }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    app.kubernetes.io/component: backup
  annotations:
    checkov.io/skip1: CKV_K8S_11=A CPU request and no CPU limit (ADR-0012)
spec:
  schedule: {{ .Values.postgresql.backup.schedule | quote }}
  # revisionHistoryLimit is alpha (CronJobExecutionHistory feature gate) and absent
  # from clusters without it — use the GA split fields so SSA never rejects the object.
  successfulJobsHistoryLimit: 3
  failedJobsHistoryLimit: 3
  jobTemplate:
    spec:
      # A hung pg_dump ends at the deadline and fails the Job (BackupJobFailed, and BackupTooOld).
      activeDeadlineSeconds: {{ .Values.postgresql.backup.deadlineSeconds }}
      template:
        metadata:
          # What the database's NetworkPolicy admits (db-network-policy.yaml).
          labels:
{{- include "app-lib.labels" . | nindent 12 }}
            app.kubernetes.io/component: backup
        spec:
          # These Pods never call the Kubernetes API.
          automountServiceAccountToken: false
          restartPolicy: OnFailure
          securityContext:
            runAsNonRoot: true
            runAsUser: 10001
            runAsGroup: {{ include "app-lib.pgFsGroup" . }}
            # The backup volume's group, the same in every Pod that mounts it (chart.pgFsGroup).
            fsGroup: {{ include "app-lib.pgFsGroup" . }}
            fsGroupChangePolicy: OnRootMismatch
            # RuntimeDefault seccomp is the one restricted-PSS control this pod was
            # still missing (container caps are already dropped below); without it
            # the pod is rejected on an enforcing cluster.
            seccompProfile:
              type: RuntimeDefault
          {{- include "app-lib.backupAffinity" . | nindent 10 }}
          containers:
            - name: pg-backup
              image: {{ include "app-lib.image" (dict "image" .Values.postgresql.clientImage) }}
              command:
                - /bin/sh
                - -c
                - |
                  set -euo pipefail
                  . /pg-lib/pg-client-lib.sh || exit 1
                  echo "Starting PostgreSQL backup ..."
                  TIMESTAMP=$(date +%Y%m%d-%H%M%S)
                  BACKUP_FILE="/backup/{{ include "app-lib.name" . }}-${TIMESTAMP}.sql.gz"
                  # A dump that fails stays a .partial, which the restore check never picks.
                  pg_dump -h "${DB_HOST}" -U "${DB_USER}" -d "${DB_NAME}" | gzip > "${BACKUP_FILE}.partial"
                  mv "${BACKUP_FILE}.partial" "${BACKUP_FILE}"
                  echo "Backup created: ${BACKUP_FILE}"
                  find /backup \( -name "*.sql.gz" -o -name "*.sql.gz.partial" \) -mtime +{{ .Values.postgresql.backup.retentionDays }} -delete 2>/dev/null || true
                  echo "Backup and cleanup completed."
              env:
                - name: DB_HOST
                  value: {{ include "app-lib.fullname" . }}-postgresql
                - name: DB_PORT
                  value: {{ include "app-lib.dbPort" . | quote }}
                - name: PGPORT
                  value: {{ include "app-lib.dbPort" . | quote }}
                # The credentials are files (the volume below); files/pg-client-lib.sh reads them.
                - name: DB_USER_FILE
                  value: /run/secrets/db/username
                - name: DB_NAME_FILE
                  value: /run/secrets/db/database
                - name: DB_PASSWORD_FILE
                  value: /run/secrets/db/password
              volumeMounts:
                - name: backup-volume
                  mountPath: /backup
                - name: tmp
                  mountPath: /tmp
                - name: db-credentials
                  mountPath: /run/secrets/db
                  readOnly: true
                - name: pg-client-lib
                  mountPath: /pg-lib
                  readOnly: true
              resources:
{{- include "app-lib.resources" .Values.resources.pgBackup | nindent 16 }}
              securityContext:
                allowPrivilegeEscalation: false
                readOnlyRootFilesystem: true   # writable paths are /backup and the /tmp emptyDir
                capabilities:
                  drop: ["ALL"]
          volumes:
            - name: backup-volume
              persistentVolumeClaim:
                claimName: {{ include "app-lib.fullname" . }}-pg-backup-pvc
            - name: tmp
              emptyDir:
                medium: Memory
                sizeLimit: 128Mi
            - name: db-credentials
              {{- include "app-lib.pgClientSecretsVolume" (dict "ctx" . "user" "username" "database" "database" "password" "password") | nindent 14 }}
            - name: pg-client-lib
              configMap:
                name: {{ include "app-lib.fullname" . }}-pg-client-lib
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ include "app-lib.fullname" . }}-pg-backup-pvc
  namespace: {{ include "app-lib.dbNamespace" . }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    app.kubernetes.io/component: backup
spec:
  accessModes:
    - ReadWriteOnce
  {{- with .Values.postgresql.backup.storage.className }}
  storageClassName: {{ . }}
  {{- end }}
  resources:
    requests:
      storage: {{ .Values.postgresql.backup.storage.size | quote }}
{{- end }}
{{- end -}}
