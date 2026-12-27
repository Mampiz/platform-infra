# Recordings

Both come from the log of a real `platform-e2e` run. To make them again, with [agg](https://github.com/asciinema/agg):

```bash
gh run view RUN_ID --log > run.log
docs/assets/make-casts.py run.log
agg --font-size 16 --theme asciinema --idle-time-limit 1 --last-frame-duration 4 docs/assets/bootstrap.cast docs/assets/bootstrap.gif
agg --font-size 16 --theme asciinema --idle-time-limit 1 --last-frame-duration 4 docs/assets/verify.cast docs/assets/verify.gif
```

# Screenshots

The `screenshots` workflow builds the platform on kind, gives it five minutes and a half of load with [`capture/`](capture) and photographs Argo CD and Grafana. Look at the images before committing them:

```bash
gh workflow run screenshots.yml
gh run download RUN_ID -n screenshots -D shots
```

# Diagram

`docs/assets/make-diagram.py` draws both themes. The logos in `icons/` are from [Simple Icons](https://simpleicons.org).
