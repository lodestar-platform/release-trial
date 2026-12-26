#!/usr/bin/env bash
# tools.sh install NAME...: the shared CI asks the project for its tools. This project needs uv alone, at the
# version and checksum of mise.lock (linux-x64), in .tools/bin. Other names are refused.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
[[ "${1:-}" == install && $# -gt 1 ]] || {
  echo "usage: tools.sh install uv" >&2; exit 2
}
for name in "${@:2}"; do
  [[ "${name}" == uv ]] || {
    echo "tools.sh: no tool '${name}' here" >&2; exit 2
  }
done

pin="$(python3 -c 'import tomllib
entry = tomllib.load(open("mise.lock", "rb"))["tools"]["aqua:astral-sh/uv"][0]["platforms.linux-x64"]
print(entry["url"], entry["checksum"].removeprefix("sha256:"))')"
read -r url sum <<<"${pin}"
mkdir -p .tools/bin
archive=.tools/uv.tar.gz
curl --fail --silent --show-error --location --retry 3 --proto '=https' --output "${archive}" "${url}"
echo "${sum}  ${archive}" | sha256sum --check --quiet
tar -xzf "${archive}" -C .tools/bin --strip-components=1
