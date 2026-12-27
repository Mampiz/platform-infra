{{/*
One Application. Arguments: root, name, namespace, wave, sources (YAML text).

- The finalizer makes deleting an Application delete what it deployed.
- ServerSideApply: some CRDs are larger than the annotation client-side apply
  stores them in.
- Retry: admission webhooks answer a few seconds after their Deployment is
  Available, so a first sync that creates a Certificate can lose that race.
*/}}
{{- define "platform.app" -}}
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: {{ .name }}
  namespace: argocd
  annotations:
    argocd.argoproj.io/sync-wave: {{ .wave | quote }}
    argocd.argoproj.io/compare-options: ServerSideDiff=true
  finalizers:
    - resources-finalizer.argocd.argoproj.io
spec:
  project: platform
  destination:
    server: https://kubernetes.default.svc
    namespace: {{ .namespace }}
  sources:
    {{- .sources | nindent 4 }}
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
      - ServerSideApply=true
    retry:
      limit: 10
      backoff:
        duration: 5s
        factor: 2
        maxDuration: 1m
{{- end -}}

{{/* A path of this repository, at the revision being deployed. */}}
{{- define "platform.local" -}}
- repoURL: {{ .root.Values.source.repoURL }}
  targetRevision: {{ .root.Values.source.targetRevision | quote }}
  path: gitops/components/{{ .path }}
{{- end -}}
