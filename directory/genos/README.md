# Genos for Claude

Genos is a workspace for your team's chat, tasks and notes. This plugin connects Claude to your Genos workspace and
gives it eighteen skills for working there, so plans, decisions and progress are written down while you work.

## What is in the plugin

- **The Genos connector.** Claude reads and changes your Genos tasks, milestones, notes and comments through the Genos
  MCP server at `https://api.genosai.dev/api/public/v1/mcp/core`. You sign in with your own Genos account, and Claude
  can do only what that account can already do. The plugin contains no API key or token.
- **Eighteen skills:**
  - Start here: `/genos:setup` (once), `/genos:sync` (after a plugin update)
  - Your day: `/genos:catchup`, `/genos:wrapup`, `/genos:weekly-review`, `/genos:triage`, `/genos:unread-summary`,
    `/genos:comments-waiting-on-me`
  - Plans and tasks: `/genos:plan-project`, `/genos:create-task`, `/genos:tidy-board`, `/genos:handoff`
  - Writing things down: `/genos:record-decision`, `/genos:meeting-notes`, `/genos:write-summary`,
    `/genos:write-html-summary`, `/genos:html-page`, `/genos:dashboard-page`

It contains no scripts and no hooks: nothing in this plugin runs on your computer by itself.

## What you need

A Genos account on a plan that includes the connector: **Core or above**. The first month of Core is free for new
users. Sign up at <https://genosai.dev>.

## First steps

1. Connect Genos and sign in. Genos shows its own approval page, which names the app and the permissions it asks for.
   In Claude Code, run `/mcp`, choose **genos** and sign in.
2. Run `/genos:setup`. It checks the connection, shows you the Genos working rules, and writes them to the memory file
   you choose, only after your yes.
3. Ask for something: "Catch me up on my Genos tasks", or "Plan the website launch in Genos".

## What it reads and sends

- **To Genos** (`api.genosai.dev`): when Claude uses a Genos tool, your request and the data that request needs. Genos
  runs it with your own permissions.
- **On your computer:** only `/genos:setup` and `/genos:sync` touch files, and only in Claude Code. They read your Claude
  memory files (such as `CLAUDE.md`) to find the Genos rules, show you the change, and write the one file you choose
  after your yes. If that is your private project file, setup also adds it to `.gitignore`.

The plugin itself stores nothing and sends nothing anywhere else.

## Good to know

Genos does not show a confirmation card for changes made through this connector. The skills tell Claude to ask you
before a change that cannot be undone or that touches other people, so check what Claude is about to do. Genos marks
each change with the app it came through. Review or disconnect an app at any time in Genos, under
**Settings → Developer → Connected apps**.

## Privacy, help and source

- Privacy policy: <https://genosai.dev/privacy>
- Terms: <https://genosai.dev/terms>
- Help: <https://genosai.dev/support>
- Source: <https://github.com/genos-tech/genos-claude-plugin>, folder `directory/genos`. The same repository holds a
  second edition for Claude Code with optional reminder hooks; install one edition, not both.

MIT license.
