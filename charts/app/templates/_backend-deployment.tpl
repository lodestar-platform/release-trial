{{- define "app-lib.backend-deployment" -}}
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "app-lib.fullname" . }}-backend
  namespace: {{ .Release.Namespace }}
  labels:
{{- include "app-lib.labels" . | nindent 4 }}
    app.kubernetes.io/component: backend
  annotations:
    checkov.io/skip1: CKV_K8S_11=A CPU request and no CPU limit (ADR-0012)
    checkov.io/skip2: CKV_K8S_21=The namespace comes from the release (helm --namespace), not from the file
spec:
  # Omit replicas when the HPA owns scaling: a static value here would be
  # three-way-merged back on every `helm upgrade`, clobbering the live count
  # (C-M4). The HPA's minReplicas is the effective floor when enabled.
  {{- if not .Values.hpa.backend.enabled }}
  replicas: {{ .Values.replicas.backend }}
  {{- end }}
  revisionHistoryLimit: 3
  # Zero-downtime: never fewer ready Pods than desired; the readiness probe gates each step.
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: {{ .Values.rollout.maxSurge }}
      maxUnavailable: 0
  minReadySeconds: {{ .Values.rollout.minReadySeconds }}
  progressDeadlineSeconds: {{ .Values.rollout.progressDeadlineSeconds }}
  selector:
    matchLabels:
{{- include "app-lib.selectorLabels" . | nindent 6 }}
      app.kubernetes.io/component: backend
  template:
    metadata:
      labels:
{{- include "app-lib.labels" . | nindent 8 }}
        app.kubernetes.io/component: backend
      annotations:
        # Rolling update on ConfigMap change (Helm recomputes the hash).
        checksum/config: {{ include "app-lib.configmap" . | sha256sum }}
        {{- /* The app Secret is mounted as files, which the kubelet refreshes but the app reads at start.
               Only a Secret the chart renders (secret.yaml) can be hashed: with existingSecret or
               externalSecret it renders nothing, so there is no annotation. */}}
        {{- with include "app-lib.secret" . | trim }}
        checksum/secret: {{ . | sha256sum }}
        {{- end }}
    spec:
      serviceAccountName: {{ include "app-lib.serviceAccountName" . }}
      automountServiceAccountToken: {{ .Values.serviceAccount.automountServiceAccountToken }}
      {{- include "app-lib.imagePullSecrets" . | indent 6 }}
      securityContext:
        runAsNonRoot: true
        runAsUser: 10001
        # The group of the image's files (the Dockerfile's chown, the backend's passwd entry).
        runAsGroup: 10001
        fsGroup: 10001
        seccompProfile:
          type: RuntimeDefault
      {{- with include "app-lib.extraInitContainers" . }}
      initContainers:
        {{- . | nindent 8 }}
      {{- end }}
      containers:
        - name: backend
          image: {{ include "app-lib.image" (dict "image" .Values.images.backend) }}
          imagePullPolicy: {{ .Values.imagePullPolicy }}
          # The Python launcher serves the ASGI app with Uvicorn, in this one process. It reads
          # BACKEND_{BIND,PORT}, BACKEND_GRACEFUL_TIMEOUT_SECONDS and BACKEND_KEEPALIVE_TIMEOUT from the ConfigMap.
          command:
            - /usr/bin/tini
            - -s
            - --
            - /app/.venv/bin/python
            - -m
            - app.backend.serve
          envFrom:
            - configMapRef:
                name: {{ include "app-lib.fullname" . }}-config
          # The Secret is files under SECRETS_DIR, never env. The settings build the Postgres URL from
          # DB_HOST/DB_PORT/DB_NAME (ConfigMap) and DB_USER/DB_PASSWORD (files). A SECRETS_DIR that is
          # not mounted stops the backend instead of falling back to local SQLite.
          env:
            # The node's IP (downward API), so the app can reach a node-local agent, for example an
            # OpenTelemetry collector DaemonSet on hostPort (http://$(HOST_IP):4318).
            - name: HOST_IP
              valueFrom:
                fieldRef:
                  fieldPath: status.hostIP
            - name: SECRETS_DIR
              value: {{ include "app-lib.appSecretsDir" . }}
            # Names this release's rate-limit keys and traces, so releases that share a store do not mix.
            - name: SERVICE_NAME
              value: {{ include "app-lib.fullname" . | quote }}
            {{- include "app-lib.dbCaEnv" . | nindent 12 }}
            {{- with .Values.observability.tracing }}
            {{- if .enabled }}
            - name: TRACING_ENABLED
              value: "true"
            - name: OTEL_EXPORTER_OTLP_ENDPOINT
              value: {{ .endpoint | quote }}
            - name: TRACING_SAMPLE_RATIO
              value: {{ .sampleRatio | quote }}
            {{- if .serviceName }}
            - name: OTEL_SERVICE_NAME
              value: {{ .serviceName | quote }}
            {{- end }}
            {{- end }}
            {{- end }}
            {{- if .Values.cspReporting.enabled }}
            - name: CSP_REPORT_ENABLED
              value: "true"
            {{- end }}
            {{- if or (eq .Values.edge.hsts "edge") (and (eq .Values.edge.hsts "auto") (eq .Values.edge.mode "tunnel")) }}
            - name: HSTS_ENABLED
              value: "false"
            {{- end }}
          ports:
            - name: http
              containerPort: {{ include "app-lib.backendPort" . }}
              protocol: TCP
            - name: metrics
              containerPort: {{ include "app-lib.metricsPort" . }}
              protocol: TCP
          resources:
{{- include "app-lib.resources" .Values.resources.backend | nindent 12 }}
          # Startup and liveness are process-only (/healthz): the migration Job can outlast the startup
          # budget, and a Pod must not be restarted for waiting on it. Only readiness checks the schema.
          startupProbe:
            httpGet:
              path: {{ include "app-lib.backendLivePath" . }}
              port: http
            failureThreshold: 30
            periodSeconds: 5
            timeoutSeconds: 3
          readinessProbe:
            httpGet:
              path: {{ include "app-lib.backendReadyPath" . }}
              port: http
            initialDelaySeconds: 10
            periodSeconds: 10
            timeoutSeconds: 5
            failureThreshold: 3
          livenessProbe:
            httpGet:
              path: {{ include "app-lib.backendLivePath" . }}
              port: http
            initialDelaySeconds: 30
            periodSeconds: 15
            timeoutSeconds: 5
            failureThreshold: 3
          lifecycle:
            preStop:
              # Let the endpoint leave the Services before SIGTERM. The native sleep action: the
              # image has no shell to exec (GA in Kubernetes 1.34).
              sleep:
                seconds: {{ .Values.shutdown.preStopSeconds }}
          volumeMounts:
            - name: tmp
              mountPath: /tmp
            {{- include "app-lib.appSecretVolumeMount" . | nindent 12 }}
            {{- include "app-lib.dbCaVolumeMount" . | nindent 12 }}
          securityContext:
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true   # writable paths are emptyDir below (C-L4)
            capabilities:
              drop: ["ALL"]
      volumes:
        - name: tmp
          emptyDir:
            medium: Memory
            sizeLimit: 128Mi
        {{- include "app-lib.appSecretVolume" . | nindent 8 }}
        {{- include "app-lib.dbCaVolume" . | nindent 8 }}
      terminationGracePeriodSeconds: {{ include "app-lib.backendTerminationGrace" . }}
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: kubernetes.io/hostname
          whenUnsatisfiable: DoNotSchedule
          labelSelector:
            matchLabels:
              app.kubernetes.io/component: backend
          matchLabelKeys: [pod-template-hash]
      affinity:
        podAntiAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
            - weight: 100
              podAffinityTerm:
                labelSelector:
                  matchLabels:
                    app.kubernetes.io/component: backend
                topologyKey: kubernetes.io/hostname
{{- end -}}
