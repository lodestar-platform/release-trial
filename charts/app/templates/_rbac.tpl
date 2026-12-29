{{- define "app-lib.rbac" -}}
{{/*
   Minimal RBAC: the service account may read ConfigMaps in its own namespace.

   It is deliberately granted NO Secrets. Workloads consume Secrets as mounted
   volumes (or secretKeyRef), which the kubelet resolves at pod creation — no in-cluster secret
   read permission is required. Granting get/list/watch on all Secrets in the
   namespace would let any compromised workload dump every Secret (incl. the DB
   password), so it is removed here. If you enable an in-namespace controller that
   genuinely needs to read Secrets (e.g. External Secrets Operator), give it its
   own narrowly-scoped Role instead of broad access on this SA.

   Rendered only with rbac.create=true. By default the admin bootstrap (scripts/k8s-bootstrap.sh)
   renders this template with --show-only and applies it, so the deployer holds no RBAC rights.
   resource-policy keep: switching rbac.create off later must not make Helm delete them.
*/}}
{{- if .Values.rbac.create }}
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: {{ include "app-lib.fullname" . }}-role
  namespace: {{ .Release.Namespace }}
  annotations:
    helm.sh/resource-policy: keep
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
rules:
  - apiGroups: [""]
    resources: ["configmaps"]
    verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: {{ include "app-lib.fullname" . }}-binding
  namespace: {{ .Release.Namespace }}
  annotations:
    helm.sh/resource-policy: keep
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: {{ include "app-lib.fullname" . }}-role
subjects:
  - kind: ServiceAccount
    name: {{ include "app-lib.serviceAccountName" . }}
    namespace: {{ .Release.Namespace }}
{{- end }}
{{- end -}}
