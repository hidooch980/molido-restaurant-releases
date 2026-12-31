#!/usr/bin/env bash
# Update ONLY the MOLIDO Restaurant links on the unified download page
# hidooch980/molido-releases docs/index.html to the latest restaurant release.
# Needs UNIFIED_PAGE_TOKEN: PAT with contents:write on hidooch980/molido-releases.
set -euo pipefail
: "${UNIFIED_PAGE_TOKEN:?UNIFIED_PAGE_TOKEN is required}"
TAG="$(GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}" gh release view --repo hidooch980/molido-restaurant-releases --json tagName -q .tagName)"
VERSION="${TAG#v}"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
AUTH="$(printf 'x-access-token:%s' "$UNIFIED_PAGE_TOKEN" | base64 -w0)"
git -c http.extraheader="AUTHORIZATION: basic $AUTH" clone -q --depth 1 https://github.com/hidooch980/molido-releases.git "$WORK/unified"
cd "$WORK/unified"
for attempt in 1 2 3 4 5; do
  git checkout -q -- docs/index.html
  VERSION="$VERSION" node -e '
    const fs = require("fs");
    const v = process.env.VERSION;
    const fa = v.replace(/[0-9]/g, (d) => "۰۱۲۳۴۵۶۷۸۹"[d]);
    const p = "docs/index.html";
    let html = fs.readFileSync(p, "utf8");
    const base = "https://github.com/hidooch980/molido-restaurant-releases/releases/download/v";
    html = html.replace(/https:\/\/github\.com\/hidooch980\/molido-restaurant-releases\/releases\/download\/v[0-9.]+\/molido-restaurant-setup-[0-9.]+\.exe/g, base + v + "/molido-restaurant-setup-" + v + ".exe");
    html = html.replace(/https:\/\/github\.com\/hidooch980\/molido-restaurant-releases\/releases\/download\/v[0-9.]+\/molido-restaurant-android\.apk/g, base + v + "/molido-restaurant-android.apk");
    html = html.replace(/(href="https:\/\/github\.com\/hidooch980\/molido-restaurant-releases\/releases\/download\/v[0-9.]+\/molido-restaurant-setup-[0-9.]+\.exe">)دانلود مستقیم نسخه [۰-۹.]+ ویندوز/g, "$1دانلود مستقیم نسخه " + fa + " ویندوز");
    html = html.replace(/دانلود مستقیم اپلیکیشن اندروید مولیدو رستوران \(APK\) — نسخهٔ [۰-۹.]+/g, "دانلود مستقیم اپلیکیشن اندروید مولیدو رستوران (APK) — نسخهٔ " + fa);
    html = html.replace(
      /(<h2>مولیدو رستوران و کافه<\/h2>\s*<span class="ver">نسخه عمومی فعلی: )[۰-۹.]+/g,
      "$1" + fa
    );
    fs.writeFileSync(p, html);
  '
  if git diff --quiet -- docs/index.html; then echo "unified page already at $VERSION"; exit 0; fi
  git config user.name "github-actions[bot]"
  git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
  git add docs/index.html
  git commit -q -m "website: sync MOLIDO Restaurant download links to $VERSION"
  if git -c http.extraheader="AUTHORIZATION: basic $AUTH" push -q origin HEAD:main; then echo "unified page updated to $VERSION"; exit 0; fi
  git -c http.extraheader="AUTHORIZATION: basic $AUTH" fetch -q origin main
  git reset -q --hard origin/main
  sleep $((5 * attempt))
done
echo "::warning::could not update unified page after 5 attempts"
exit 0
