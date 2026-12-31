# Mac Server Tracker

Menu bar app that lists the dev servers running on your Mac, grouped by repo, with the port, branch, worktree and uptime of each. You can open them in the browser or your editor, or kill them.

## Install

Download the latest version from [Releases](https://github.com/joshbolland/mac-server-tracker/releases/latest), unzip it and drag it to Applications. It should run on macOS 14 and up, but it's only been tested on 26.

To build it yourself you need Xcode or its Command Line Tools (`xcode-select --install`), with Swift 6.

```sh
git clone https://github.com/joshbolland/mac-server-tracker.git
cd mac-server-tracker
./build.sh
```

That puts the app in `/Applications` and opens it. macOS may ask about Documents, Desktop or Downloads, because the app reads branch names out of `.git` in your projects.

## Usage

Anything of yours listening on a TCP port counts as a dev server, unless it runs directly from your home folder, or from a dotfolder or system folder. Apps, coding agents, Homebrew databases and the like go under Other, and Kill all skips them.

Kill sends SIGTERM, then SIGKILL after 3 seconds. It also kills whatever launched the server (npm, nodemon etc.) so it doesn't come straight back, unless that's your terminal, editor or a coding agent, or it's running other servers too.

To get the list in a terminal:

```sh
"/Applications/Mac Server Tracker.app/Contents/MacOS/MacServerTracker" --list
```

MIT licensed, see [LICENSE](LICENSE).
