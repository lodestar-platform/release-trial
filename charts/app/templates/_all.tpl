{{- /*
app-lib.all renders every object of the library; a project's templates/app.yaml calls it. validate-values
is first: it renders nothing, and its message is the one to see for values that would fail further on.
*/ -}}
{{- define "app-lib.all" -}}
{{- include "app-lib.init" . -}}
{{- range $name := list "validate-values" "namespace-app" "namespace-db" "rbac" "serviceaccount" "configmap" "secret" "externalsecret" "services" "db-secret" "database-external" "postgresql-statefulset" "db-network-policy" "pg-client-lib-configmap" "pg-backup-cronjob" "pg-backup-verify-configmap" "pg-backup-verify-cronjob" "backend-deployment" "frontend-deployment" "migration-job" "waf-proxy" "hpa" "pdb" "network-policy" "httproute" "ingress" "gke-policies" "servicemonitor" "podmonitoring" "prometheusrule" "gmp-rules" "gmp-cluster-rules" "dashboards" "release-test" }}
---
{{ include (printf "app-lib.%s" $name) $ }}
{{- end }}
{{- end -}}
