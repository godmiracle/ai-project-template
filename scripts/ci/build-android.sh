#!/usr/bin/env bash

set -Eeuo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root_dir"

dist_dir="${ANDROID_DIST_DIR:-dist/android}"
if [[ "$dist_dir" != /* ]]; then
  dist_dir="$root_dir/$dist_dir"
fi
mkdir -p "$dist_dir"
for generated_file in "$dist_dir"/*; do
  if [[ -f "$generated_file" ]]; then
    rm -f "$generated_file"
  fi
done

gradlew="${ANDROID_GRADLEW:-./gradlew}"
if [[ "$gradlew" != */* ]]; then
  gradlew="./$gradlew"
fi

if [[ ! -f "$gradlew" ]]; then
  echo "找不到 Gradle wrapper：${gradlew}。请设置 ANDROID_GRADLEW。" >&2
  exit 1
fi

if [[ ! -x "$gradlew" ]]; then
  chmod +x "$gradlew"
fi

build_task="${ANDROID_BUILD_TASK:-assembleRelease}"
"$gradlew" "$build_task" --no-daemon

apk_path="${ANDROID_APK_PATH:-}"
if [[ -n "$apk_path" && ! -f "$apk_path" ]]; then
  echo "ANDROID_APK_PATH 不存在：${apk_path}" >&2
  exit 1
fi

if [[ -z "$apk_path" ]]; then
  apk_candidates=()
  while IFS= read -r candidate; do
    apk_candidates+=("$candidate")
  done < <(find . -type f -path '*/build/outputs/apk/release/*.apk' ! -name '*-unaligned.apk' -print | sort)

  if [[ ${#apk_candidates[@]} -ne 1 ]]; then
    echo "自动找到 ${#apk_candidates[@]} 个 Release APK，无法安全选择。" >&2
    printf '  %s\n' "${apk_candidates[@]}" >&2
    echo "请设置仓库变量 ANDROID_APK_PATH。" >&2
    exit 1
  fi
  apk_path="${apk_candidates[0]}"
fi

android_sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [[ -z "$android_sdk" ]]; then
  echo "ANDROID_HOME/ANDROID_SDK_ROOT 未设置，无法读取 APK 版本。" >&2
  exit 1
fi

aapt_candidates=()
if [[ -n "${AAPT:-}" ]]; then
  aapt_candidates+=("$AAPT")
else
  while IFS= read -r candidate; do
    aapt_candidates+=("$candidate")
  done < <(find "$android_sdk/build-tools" -type f \( -name aapt2 -o -name aapt \) -perm -111 -print 2>/dev/null | sort)
fi
if [[ ${#aapt_candidates[@]} -eq 0 ]]; then
  echo "找不到 aapt/aapt2，无法验证 APK 元数据。" >&2
  exit 1
fi

badging=""
for aapt in "${aapt_candidates[@]}"; do
  if badging="$("$aapt" dump badging "$apk_path" 2>/dev/null)"; then
    break
  fi
done
if [[ -z "$badging" ]]; then
  echo "无法读取 APK 元数据：${apk_path}" >&2
  exit 1
fi

version="$(printf '%s\n' "$badging" | sed -n "s/.*versionName='\([^']*\)'.*/\1/p" | head -n 1)"
package_name="$(printf '%s\n' "$badging" | sed -n "s/^package: name='\([^']*\)'.*/\1/p" | head -n 1)"
if [[ -z "$version" || "$version" == "null" || -z "$package_name" ]]; then
  echo "APK 缺少可识别的 package/versionName：${apk_path}" >&2
  exit 1
fi

if [[ "${GITHUB_REF:-}" == refs/tags/v* && "${REQUIRE_TAG_VERSION_MATCH:-true}" == true ]]; then
  tag_version="${GITHUB_REF_NAME#v}"
  if [[ "$tag_version" != "$version" ]]; then
    echo "Tag 版本 ${tag_version} 与 APK versionName ${version} 不一致。" >&2
    exit 1
  fi
fi

apksigner="${APKSIGNER:-}"
if [[ -z "$apksigner" ]]; then
  apksigner="$(command -v apksigner 2>/dev/null || true)"
fi
if [[ -z "$apksigner" && -n "$android_sdk" ]]; then
  apksigner="$(find "$android_sdk/build-tools" -type f -name apksigner -perm -111 -print 2>/dev/null | sort | tail -n 1 || true)"
fi

signed=false
if [[ -n "$apksigner" ]] && "$apksigner" verify "$apk_path" >/dev/null 2>&1; then
  signed=true
fi

is_tag_release=false
if [[ "${GITHUB_REF:-}" == refs/tags/v* ]]; then
  is_tag_release=true
fi
if [[ "$is_tag_release" == true && "${REQUIRE_SIGNED_RELEASE:-true}" == true && "$signed" != true ]]; then
  echo "Tag Release 要求已签名 APK，但验证失败：${apk_path}" >&2
  echo "请配置 Android Release signing，或显式设置 REQUIRE_SIGNED_RELEASE=false。" >&2
  exit 1
fi

repository_name="${GITHUB_REPOSITORY:-}"
if [[ -n "$repository_name" ]]; then
  repository_name="${repository_name##*/}"
fi
artifact_name="${ANDROID_ARTIFACT_NAME:-$repository_name}"
if [[ -z "$artifact_name" ]]; then
  artifact_name="$(basename "$root_dir")"
fi
artifact_name="$(printf '%s' "$artifact_name" | sed 's/[^A-Za-z0-9._-]/-/g')"
version_slug="$(printf '%s' "$version" | sed 's/[^A-Za-z0-9._-]/-/g')"
suffix=""
if [[ "$signed" != true ]]; then
  suffix="_unsigned"
fi

output_name="${artifact_name}_${version_slug}${suffix}.apk"
output_path="$dist_dir/$output_name"
cp "$apk_path" "$output_path"

(cd "$dist_dir" && sha256sum "$output_name" > SHA256SUMS)
cat > "$dist_dir/BUILD_INFO.txt" <<EOF
platform=android
package=$package_name
versionName=$version
signed=$signed
source=$apk_path
EOF

echo "Android artifact: $output_path"
