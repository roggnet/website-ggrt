# ggrt.roggnet.com

The ggrt website: a landing page, [news](content/news/) and the docs. The
docs live in [roggnet/ggrt](https://github.com/roggnet/ggrt/tree/master/docs)
and are pulled in at build time:

- `/docs/` has the latest release.
- `/docs/vX.Y/` has older minor versions, picked from the Versions menu.
  Only the latest one is searchable.

It's built with [Hugo](https://gohugo.io) and the
[Hextra](https://imfing.github.io/hextra/) theme, a Hugo module pinned in
`go.mod`, so building needs Go as well. The site also serves `llms.txt` and
each page as Markdown, for agents.

```bash
make dev                      # preview ../ggrt/docs at http://localhost:1313
make dev DOCS=../ggrt-x/docs  # preview another checkout's docs
make serve                    # preview with the released docs
make build                    # build into public/
REF=master ./build.sh         # build with master's docs at /docs/
```

Plain `hugo server` shows no docs: `build.sh` writes the config that
mounts them.

The Deploy workflow publishes the site on every push, daily, and on a
`ggrt-release` dispatch. Run it by hand with a `ref` to publish other docs,
e.g. `gh workflow run deploy.yml -f ref=master`.
