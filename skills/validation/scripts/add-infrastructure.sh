#!/usr/bin/env bash
# add-infrastructure.sh <project-dir> [--package <p>]
#
# Adds the validation infrastructure to a Triptych project, skipping every piece that is already there:
#   - ConstructorValidation and FieldViolation (a violation as field + message) in core's cross.validation package
#   - quarkus-hibernate-validator in core/pom.xml
#   - the shared mappers of the invalid branch, for each module that exists: cross.jsonapi.ViolationJson with
#     of(violations) and cross.jsonapi.BadRequest (logs <OP>_INVALID, answers 400) in inbound-http-jsonapi, cross.htmlrender.FormErrors in inbound-http-json-vm
#   - ValidationArchitectureTest (rule: inbound modules construct Parsed* types only through parse())
#     and archunit.properties with failOnEmptyShould=true in app-server
#   - the validation.md link in README.md's "## Architecture" section
# Touches no endpoint and no consumer. Never commits.
#   --package  default: the package of app-server's AppServerBootTest
set -euo pipefail
source "$(dirname "$0")/lib.sh"

[ $# -ge 1 ] && [ "${1:0:1}" != - ] || die "usage: add-infrastructure.sh <project-dir> [--package <p>]"
dir=$1; shift
package=""
while [ $# -gt 0 ]; do
  case $1 in
    --package) package=${2:?--package needs a value}; shift ;;
    *) die "unknown argument $1" ;;
  esac
  shift
done

require_triptych "$dir"
dir=$(cd "$dir" && pwd)
[ -n "$package" ] || package=$(detect_package "$dir")
check_package "$package"
pkg_path=${package//.//}
app=$dir/app-server

grep -q '<artifactId>archunit-junit5</artifactId>' "$app/pom.xml" \
  || die "app-server has no ArchUnit dependency: run the triptych conformance check first"

# ConstructorValidation: one copy per project, wherever it already lives.
if grep -rlq --include=ConstructorValidation.java 'class ConstructorValidation' "$dir/core/src/main/java" 2>/dev/null; then
  echo "kept existing ConstructorValidation"
else
  put core/ConstructorValidation.java "core/src/main/java/$pkg_path/cross/validation/ConstructorValidation.java"
fi
if grep -rlq --include=FieldViolation.java 'record FieldViolation' "$dir/core/src/main/java" 2>/dev/null; then
  echo "kept existing FieldViolation"
else
  put core/FieldViolation.java "core/src/main/java/$pkg_path/cross/validation/FieldViolation.java"
fi
add_dep "$dir/core/pom.xml" io.quarkus quarkus-hibernate-validator

# The invalid branch's mappers, one per boundary module; an existing ViolationJson (triptych's plain record)
# is kept, and an existing one without of(violations) is reported.
mappers=()
if [ -f "$dir/inbound-http-jsonapi/pom.xml" ]; then
  f=inbound-http-jsonapi/src/main/java/$pkg_path/cross/jsonapi/ViolationJson.java
  put inbound-http-jsonapi/cross/ViolationJson.java "$f"
  grep -q 'static List<ViolationJson> of(' "$dir/$f" || echo "note: $f has no of(violations); copy it from the template"
  put inbound-http-jsonapi/cross/BadRequest.java "$(dirname "$f")/BadRequest.java"
  mappers+=("$dir/$(dirname "$f")")
fi
if [ -f "$dir/inbound-http-json-vm/pom.xml" ]; then
  f=inbound-http-json-vm/src/main/java/$pkg_path/cross/htmlrender/FormErrors.java
  put inbound-http-json-vm/cross/FormErrors.java "$f"
  mappers+=("$dir/$(dirname "$f")")
fi

put app-server/devsupport/ValidationArchitectureTest.java "app-server/src/test/java/$pkg_path/devsupport/ValidationArchitectureTest.java"
props=$app/src/test/resources/archunit.properties
mkdir -p "$(dirname "$props")"
grep -qx 'archRule.failOnEmptyShould=true' "$props" 2>/dev/null || echo 'archRule.failOnEmptyShould=true' >>"$props"

# README: the link goes at the end of the "## Architecture" section (created if missing).
readme=$dir/README.md link=$(cat "$templates/fragments/readme-validation.md")
if grep -qF 'docs/architecture/validation.md' "$readme" 2>/dev/null; then
  echo "kept existing validation.md link"
elif grep -qx '## Architecture' "$readme" 2>/dev/null; then
  tmp=$(mktemp)
  awk -v link="$link" '
    { lines[NR] = $0 }
    $0 == "## Architecture" { in_section = 1; last = NR; next }
    in_section && /^#/ { in_section = 0 }
    in_section && NF { last = NR }
    END { for (i = 1; i <= NR; i++) { print lines[i]; if (i == last) print link } }' "$readme" >"$tmp"
  cat "$tmp" >"$readme"; rm -f "$tmp"
else
  printf '\n## Architecture\n\n%s\n' "$link" >>"$readme"
fi

fill "$dir/core/src/main/java/$pkg_path/cross/validation" "$app/src/test/java/$pkg_path/devsupport" ${mappers[@]+"${mappers[@]}"}

echo "Validation infrastructure in $dir (package $package): ConstructorValidation, FieldViolation, quarkus-hibernate-validator in core, the boundary mappers, ValidationArchitectureTest, README link; nothing committed"
