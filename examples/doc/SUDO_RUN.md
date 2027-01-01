# Run a Ruby application with sudo during development

## The problem

With mise or rbenv, Ruby and its gems are installed for the development user.
On a typical machine, root has no Ruby of its own.

A command like `sudo bundle exec ruby exe/my_application` may not find that
environment: sudo filters environment variables and uses a different PATH. It
can fail with `bundle: command not found`, pick another Ruby, or miss the
expected gems.

Installing Ruby separately for root does not help with sharing dependencies:
gem paths and Bundler configuration can still differ.

Finally, this command does not record the installation path for subsequent
runs:

```bash
BUNDLE_PATH="$PWD/vendor/bundle" bundle install
```

The variable only applies to that single command. Without a persistent
configuration, a later `bundle exec` may look for the dependencies elsewhere.

## Prepare the project as a regular user

From the root of the project to test, with the development Ruby active:

```bash
bundle config set --local path vendor/bundle
bundle install
bundle check
```

Bundler records `BUNDLE_PATH: "vendor/bundle"` in `.bundle/config`, so
subsequent commands do not need an exported `BUNDLE_PATH`. Add `.bundle/` and
`vendor/bundle/` to `.gitignore`: they are local files, not sources to
publish.

Install the dependencies as the regular user. A `sudo bundle install` can
create root-owned files in the project and modify the lockfile if dependency
resolution is needed.

## Using bin/sudo_run.sh

From the elx_app repository:

```bash
bin/sudo_run.sh examples/hello_app "Jean Dupont"
```

From another project, stay in its root and call the script by its path:

```bash
cd /path/to/my_project
/path/to/elx_app/bin/sudo_run.sh exe/my_application --name "Jean Dupont"
```

The first argument is a Ruby file, followed by its own arguments. Pass the
arguments separately, like any shell command; do not pass the whole command
as a single string. Quote paths containing spaces. Standard input remains
available to the application.

The script belongs to the elx_app development repository and uses its local
`RootUtils` implementation. It is not an executable installed by the gem.
In the target project, dependencies come from its own Gemfile; `-Ilib` loads
its local code without building or installing its gem.

## How the relaunch works

The script starts Bundler as the regular user to read the project
configuration, then uses `ElxApp::RootUtils.sudo_command` to build an
argument list with:

- the absolute path of the current Ruby, obtained through `RbConfig.ruby`;
- the Bundler of the active version and the project's Gemfile;
- the resolved gem and bundle paths, even without an exported `BUNDLE_PATH`;
- the Ruby load paths and the original program arguments.

sudo runs that command with `-H`, then `env` passes the Ruby/Bundler context
explicitly. No root shell configuration is loaded, and no mise or rbenv
detection is needed. Root can run the user's Ruby without owning an
installation.

`BUNDLE_FROZEN=true` is applied from the initial user-side launch through the
relaunch: a mismatch between Gemfile and lockfile raises an error instead of
modifying the lockfile. Other environment variables follow the usual sudo
policy.

## Relationship with RootUtils and exit handling

An application that includes `ElxApp::RootUtils` can call
`ensure_root_app(argv: ARGV)` directly: it uses the same command builder.
The script also serves programs without automatic elevation and always starts
the command through sudo, including for `--help`.

Conversely, `ensure_root_app` handles help and version options before
elevation. The executable must intercept `ElxApp::ExitError` and call
`exit(e.status_code)`; otherwise a normal exit can print a Ruby backtrace.
See the [full RootUtils example](ROOT_UTILS_DEMO.md).

## Checks and limits

If a launch fails, first check `ruby --version`, `bundle check` and
`bundle config get path` in the target project. If the bundle is incomplete
or the lockfile inconsistent, fix the configuration and run `bundle install`
as the regular user before retrying.

The script specs simulate sudo but really run the env, Ruby and Bundler
chain. They verify arguments with spaces, standard input, and the absence of
an exported `BUNDLE_PATH`. They do not validate the machine's sudo policy.

This workflow runs user-owned code and dependencies with root rights; it is
intended for trusted local projects. Files created by the application,
including logs, may belong to root. For a permanent installation, use a
Ruby environment and dependencies managed by root.
