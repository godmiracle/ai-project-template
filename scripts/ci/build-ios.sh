#!/usr/bin/env bash

set -Eeuo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root_dir"

dist_dir="${IOS_DIST_DIR:-dist/ios}"
if [[ "$dist_dir" != /* ]]; then
  dist_dir="$root_dir/$dist_dir"
fi
mkdir -p "$dist_dir"
for generated_file in "$dist_dir"/*; do
  if [[ -f "$generated_file" ]]; then
    rm -f "$generated_file"
  fi
done

scheme="${IOS_SCHEME:-}"
if [[ -z "$scheme" ]]; then
  echo "IOS_SCHEME 未设置。请在仓库 Variables 中配置 Xcode Scheme。" >&2
  exit 1
fi

workspace="${IOS_WORKSPACE:-}"
project="${IOS_PROJECT:-}"

if [[ -n "$workspace" && ! -d "$workspace" ]]; then
  echo "IOS_WORKSPACE 不存在：${workspace}" >&2
  exit 1
fi
if [[ -n "$project" && ! -d "$project" ]]; then
  echo "IOS_PROJECT 不存在：${project}" >&2
  exit 1
fi

if [[ -n "$workspace" && -n "$project" ]]; then
  echo "IOS_WORKSPACE 与 IOS_PROJECT 只能配置一个。" >&2
  exit 1
fi

if [[ -z "$workspace" && -z "$project" ]]; then
  workspaces=()
  projects=()
  while IFS= read -r path; do
    workspaces+=("$path")
  done < <(find . -path './.git' -prune -o -type d -name '*.xcworkspace' -print | sort)
  while IFS= read -r path; do
    projects+=("$path")
  done < <(find . -path './.git' -prune -o -type d -name '*.xcodeproj' -print | sort)

  if [[ ${#workspaces[@]} -eq 1 && ${#projects[@]} -eq 0 ]]; then
    workspace="${workspaces[0]}"
  elif [[ ${#projects[@]} -eq 1 && ${#workspaces[@]} -eq 0 ]]; then
    project="${projects[0]}"
  else
    echo "无法安全自动选择 Xcode 工程。请设置 IOS_WORKSPACE 或 IOS_PROJECT。" >&2
    printf '  workspace: %s\n' "${workspaces[@]}" >&2
    printf '  project: %s\n' "${projects[@]}" >&2
    exit 1
  fi
fi

project_args=()
if [[ -n "$workspace" ]]; then
  project_args+=("-workspace" "$workspace")
else
  project_args+=("-project" "$project")
fi

configuration="${IOS_CONFIGURATION:-Release}"
signing_mode="${IOS_SIGNING_MODE:-unsigned}"
if [[ "$signing_mode" != unsigned && "$signing_mode" != signed ]]; then
  echo "IOS_SIGNING_MODE 只能是 unsigned 或 signed。" >&2
  exit 1
fi

if [[ "$signing_mode" == signed ]]; then
  if [[ ! -x scripts/ci/prepare-ios-signing.sh ]]; then
    echo "IOS_SIGNING_MODE=signed 但缺少可执行的 scripts/ci/prepare-ios-signing.sh。" >&2
    exit 1
  fi
  scripts/ci/prepare-ios-signing.sh
fi

xcodebuild "${project_args[@]}" -scheme "$scheme" -resolvePackageDependencies

archive_root="${RUNNER_TEMP:-$root_dir/.ci-tmp}"
mkdir -p "$archive_root"
archive_name="$(printf '%s' "$scheme" | sed 's/[^A-Za-z0-9._-]/_/g')"
archive_path="$archive_root/${archive_name}.xcarchive"
rm -rf "$archive_path"

archive_args=(
  "${project_args[@]}"
  -scheme "$scheme"
  -configuration "$configuration"
  -destination "generic/platform=iOS"
  -archivePath "$archive_path"
  archive
)

if [[ "$signing_mode" == unsigned ]]; then
  archive_args+=(CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="")
fi

xcodebuild "${archive_args[@]}"

app_paths=()
while IFS= read -r path; do
  app_paths+=("$path")
done < <(find "$archive_path/Products/Applications" -type d -name '*.app' -prune -print | sort)

if [[ ${#app_paths[@]} -ne 1 ]]; then
  echo "Archive 中找到 ${#app_paths[@]} 个 iOS App，无法安全选择。" >&2
  printf '  %s\n' "${app_paths[@]}" >&2
  exit 1
fi

app_path="${app_paths[0]}"
info_plist="$app_path/Info.plist"
version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - "$info_plist")"
bundle_id="$(/usr/bin/plutil -extract CFBundleIdentifier raw -o - "$info_plist")"
if [[ -z "$version" || -z "$bundle_id" ]]; then
  echo "Archive 中缺少 CFBundleShortVersionString 或 CFBundleIdentifier。" >&2
  exit 1
fi

if [[ "${GITHUB_REF:-}" == refs/tags/v* && "${REQUIRE_TAG_VERSION_MATCH:-true}" == true ]]; then
  tag_version="${GITHUB_REF_NAME#v}"
  if [[ "$tag_version" != "$version" ]]; then
    echo "Tag 版本 ${tag_version} 与 iOS CFBundleShortVersionString ${version} 不一致。" >&2
    exit 1
  fi
fi

signed=false
if [[ "$signing_mode" == signed ]]; then
  codesign --verify --deep --strict "$app_path"
  signed=true
elif [[ -d "$app_path/_CodeSignature" ]]; then
  echo "IOS_SIGNING_MODE=unsigned，但 Archive 中仍存在代码签名。" >&2
  exit 1
fi

is_tag_release=false
if [[ "${GITHUB_REF:-}" == refs/tags/v* ]]; then
  is_tag_release=true
fi
if [[ "$is_tag_release" == true && "${REQUIRE_SIGNED_RELEASE:-true}" == true && "$signed" != true ]]; then
  echo "Tag Release 要求已签名 IPA，但当前构建是 unsigned。" >&2
  echo "请配置 iOS 分发签名，或显式设置 REQUIRE_SIGNED_RELEASE=false。" >&2
  exit 1
fi

repository_name="${GITHUB_REPOSITORY:-}"
if [[ -n "$repository_name" ]]; then
  repository_name="${repository_name##*/}"
fi
artifact_name="${IOS_ARTIFACT_NAME:-$repository_name}"
if [[ -z "$artifact_name" ]]; then
  artifact_name="$(basename "$root_dir")"
fi
artifact_name="$(printf '%s' "$artifact_name" | sed 's/[^A-Za-z0-9._-]/-/g')"
version_slug="$(printf '%s' "$version" | sed 's/[^A-Za-z0-9._-]/-/g')"
suffix=""
if [[ "$signed" != true ]]; then
  suffix="_unsigned"
fi

output_name="${artifact_name}_${version_slug}${suffix}.ipa"
output_path="$dist_dir/$output_name"
package_dir="$(mktemp -d "${TMPDIR:-/tmp}/ios-payload.XXXXXX")"
trap 'rm -rf "$package_dir"' EXIT
mkdir -p "$package_dir/Payload"
cp -R "$app_path" "$package_dir/Payload/"
(cd "$package_dir" && zip -qry "$output_path" Payload)

if command -v sha256sum >/dev/null 2>&1; then
  (cd "$dist_dir" && sha256sum "$output_name" > SHA256SUMS)
else
  (cd "$dist_dir" && shasum -a 256 "$output_name" > SHA256SUMS)
fi

cat > "$dist_dir/BUILD_INFO.txt" <<EOF
platform=ios
bundleIdentifier=$bundle_id
version=$version
signed=$signed
scheme=$scheme
EOF

echo "iOS artifact: $output_path"
