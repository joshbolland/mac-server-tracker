# Mac Server Tracker

A macOS menu bar app that lists the dev servers running on your Mac, grouped by repo, with the port, worktree, branch and uptime of each. Open one in the browser or your editor, or kill it.

It has no dependencies and makes no network requests.

## Install

Needs macOS 14 or later, and Xcode 26 to build. So far it has only been run on macOS 26.

```sh
git clone https://github.com/joshbolland/mac-server-tracker.git
cd mac-server-tracker
./build.sh
```

This builds the app, installs it to `/Applications` and opens it. It signs with your Apple Development certificate if you have one, and ad hoc if not. Set `SIGN_IDENTITY` to choose a certificate.

macOS may ask for access to Documents, Desktop or Downloads. The app uses it to read the branch of servers running from those folders. With ad hoc signing it asks again after each rebuild.

## What counts as a dev server

Any process of yours that listens on a TCP port and runs from an ordinary folder, so not your home folder itself, a hidden folder or a system one. Apps, databases, coding agents and parts of macOS go under **Other**, and "Kill all" leaves those alone.

## What Kill does

It asks the process to quit, then forces it after 3 seconds. If something like `npm` or `nodemon` started the server, that goes too, so it can't start it again. Your terminal, editor or coding agent never goes with it, nor does a launcher that is still running other servers.

Killing something under **Other** asks first. Parts of macOS can't be killed.

## Command line

```sh
"/Applications/Mac Server Tracker.app/Contents/MacOS/MacServerTracker" --list
```

## Development

```sh
swift build
swift test
```

## Licence

[MIT](LICENSE)
