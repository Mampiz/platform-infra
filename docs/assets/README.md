# Recordings

Both come from the log of a real `platform-e2e` run. To make them again, with [agg](https://github.com/asciinema/agg):

```bash
gh run view RUN_ID --log > run.log
docs/assets/make-casts.py run.log
agg --font-size 16 --theme asciinema --idle-time-limit 1 --last-frame-duration 4 docs/assets/bootstrap.cast docs/assets/bootstrap.gif
agg --font-size 16 --theme asciinema --idle-time-limit 1 --last-frame-duration 4 docs/assets/verify.cast docs/assets/verify.gif
```
