#!/usr/bin/env bash
set -euo pipefail

app_status() {
  kubectl -n argocd get application "$1" -o 'jsonpath={.status.sync.status}{" "}{.status.health.status}{" "}{.status.sync.revision}{"\n"}'
}

wait_healthy() {
  local name=$1 status
  for ((attempt=0; attempt<100; attempt++)); do
    status=$(app_status "$name")
    if [[ "$status" == "Synced Healthy "* ]]; then
      printf '%s %s\n' "$name" "$status"
      return
    fi
    sleep 3
  done
  printf '%s status: %s\n' "$name" "$status" >&2
  kubectl -n argocd get application "$name" -o yaml >&2
  return 1
}

version_at() {
  curl -fsS --max-time 3 http://127.0.0.1:8094/ |
    python3 -c 'import json,sys; print(json.load(sys.stdin)["version"])'
}

case "$1" in
  bootstrap)
    kubectl apply -f argocd/demo-application.yaml
    wait_healthy demo-app | tee logs/demo.txt
    kubectl apply -f argocd/application.yaml
    wait_healthy readings | tee logs/baseline.txt
    for ((attempt=0; attempt<25; attempt++)); do
      if [[ "$(version_at 2>/dev/null || true)" == "$BASELINE" ]]; then break; fi
      sleep 2
    done
    test "$(version_at)" = "$BASELINE"
    curl -fsS http://127.0.0.1:8094/ | tee -a logs/baseline.txt
    ;;
  observe-release)
    echo "Waiting for a new application version over HTTP" | tee logs/release.txt
    version=''
    for ((attempt=0; attempt<160; attempt++)); do
      observed=$(version_at 2>/dev/null || true)
      if [[ "$observed" =~ ^[0-9a-f]{40}$ && "$observed" != "$BASELINE" ]]; then
        version=$observed
        break
      fi
      sleep 3
    done
    if [[ -z "$version" ]]; then
      kubectl -n gitops14 get deployment,pods -o wide | tee -a logs/release.txt
      app_status readings | tee -a logs/release.txt
      kubectl -n argocd get application readings -o yaml | tee -a logs/release.txt
      exit 1
    fi
    curl -fsS http://127.0.0.1:8094/ | tee -a logs/release.txt
    wait_healthy readings | tee -a logs/release.txt
    {
      old_uid=$(kubectl -n gitops14 get deployment readings -o 'jsonpath={.metadata.uid}')
      echo "Deployment before deletion UID=$old_uid"
      start=$(date +%s)
      kubectl -n gitops14 delete deployment readings --timeout=90s
      kubectl -n gitops14 wait --for=create deployment/readings --timeout=240s
      new_uid=$(kubectl -n gitops14 get deployment readings -o 'jsonpath={.metadata.uid}')
      test "$old_uid" != "$new_uid"
      echo "Deployment after self-heal UID=$new_uid elapsed_seconds=$(($(date +%s)-start))"
      kubectl -n gitops14 rollout status deployment/readings --timeout=180s
      wait_healthy readings
    } | tee logs/self-heal.txt
    printf '%s\n' "$version" > logs/expected-version.txt
    ;;
  observe-bad)
    echo 'Waiting for deliberately invalid image tag' | tee logs/revert.txt
    for ((attempt=0; attempt<160; attempt++)); do
      image=$(kubectl -n gitops14 get deployment readings -o 'jsonpath={.spec.template.spec.containers[0].image}')
      if [[ "$image" == *:intentional-missing-lab7 ]]; then break; fi
      sleep 3
    done
    test "${image##*:}" = intentional-missing-lab7
    echo "Argo applied invalid tag: $image" | tee -a logs/revert.txt
    for ((attempt=0; attempt<60; attempt++)); do
      pods=$(kubectl -n gitops14 get pods)
      if grep -Eq 'ImagePullBackOff|ErrImagePull' <<<"$pods"; then break; fi
      sleep 2
    done
    grep -Eq 'ImagePullBackOff|ErrImagePull' <<<"$pods"
    printf '%s\n' "$pods" | tee -a logs/revert.txt
    app_status readings | tee -a logs/revert.txt
    ;;
  observe-revert)
    version=$(cat logs/expected-version.txt)
    for ((attempt=0; attempt<160; attempt++)); do
      image=$(kubectl -n gitops14 get deployment readings -o 'jsonpath={.spec.template.spec.containers[0].image}')
      if [[ "$image" == *:"$version" ]]; then break; fi
      sleep 3
    done
    test "${image##*:}" = "$version"
    wait_healthy readings | tee -a logs/revert.txt
    test "$(version_at)" = "$version"
    curl -fsS http://127.0.0.1:8094/ | tee -a logs/revert.txt
    ;;
esac
