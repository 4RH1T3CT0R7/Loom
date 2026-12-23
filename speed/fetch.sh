id=$(gh api "repos/$GITHUB_REPOSITORY/actions/artifacts?name=$1&per_page=20" -q '[.artifacts[]|select(.expired|not)][0].id // empty')
[ -n "$id" ] || exit 1
[ -n "${2:-}" ] || exit 0
gh api "repos/$GITHUB_REPOSITORY/actions/artifacts/$id/zip" > a.zip && mkdir -p $2 && unzip -q a.zip -d $2 && rm a.zip && chmod +x $2/LoomDesktop $2/speedbench $2/swift-demangle 2>/dev/null; ls $2 | head -20
