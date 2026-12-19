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
./build.sh server                         # preview at http://localhost:1313
GGRT_DOCS=../ggrt/docs ./build.sh server  # preview a local docs checkout
REF=master ./build.sh                     # build with master's docs at /docs/
```

The Deploy workflow publishes the site on every push, daily, and on a
`ggrt-release` dispatch. Run it by hand with a `ref` to publish other docs,
e.g. `gh workflow run deploy.yml -f ref=master`.
