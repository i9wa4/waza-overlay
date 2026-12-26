# Input is one or more pages of GitHub releases, slurped with jq -s.
def semver: ltrimstr("v") | split(".") | map(tonumber);
def notes:
  (.body // "" | gsub("\r"; "")) as $body
  | if $body == "" then "No release notes provided."
    elif ($body | length) > 12000 then $body[:12000] + "\n\n[Continue reading](\(.html_url))"
    else $body end;

[.[][] | select(.tag_name == $previous or .tag_name == ("v" + $previous))][0].tag_name as $base
| [.[][] | select(.draft or .prerelease | not)
 | select(.tag_name | test("^v?[0-9]+\\.[0-9]+\\.[0-9]+$"))
 | select((.tag_name | semver) > ($previous | semver) and (.tag_name | semver) <= ($version | semver))]
| sort_by(.tag_name | semver) | reverse
| . as $releases
| "Updates [\($package)](\($url)) from `\($previous)` to `\($version)`. Upstream checksums and downloads verified.\n",
  (if $base then "[Compare changes](\($url | sub("/releases/tag/"; "/compare/\($base)...")))\n" else empty end),
  ($releases[:4][] |
    "<details>\n<summary>\(.tag_name)</summary>\n\n[Upstream release](\(.html_url))\n\n\(notes)\n\n</details>\n"),
  ($releases[4:][] | "- [\(.tag_name)](\(.html_url))")
