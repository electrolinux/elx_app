# Contributing to ElxApp

Bug reports, documentation improvements and pull requests are welcome
on [GitHub](https://github.com/electrolinux/elx_app).

## Development setup

```sh
bin/setup
bundle exec rake
```

`bundle exec rake` runs the RSpec suite and RuboCop; both must be green
before a pull request can be reviewed.

## Pull requests

1. Fork, then create a branch from `main`.
2. Add or update specs for the behavior you change.
3. Add a CHANGELOG entry under `[Unreleased]` when user-facing.
4. Write commits in English and keep the CI green.

## Reporting issues

Open a GitHub issue with the gem version (`gem list elx_app`), the Ruby
version (`ruby -v`), and the smallest reproduction case you can build.
