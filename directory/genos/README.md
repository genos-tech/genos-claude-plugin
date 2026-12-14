# Genos for Claude

Genos is a workspace for your team's chat, tasks and notes. This plugin connects Claude to your Genos workspace and
gives it seventeen skills for working there, so plans, decisions and progress are written down while you work.

## What is in the plugin

- **The Genos connector.** Claude reads and changes your Genos tasks, milestones, notes and comments. You sign in with
  your own Genos account, and Claude can do only what that account can already do.
- **Seventeen skills:**
  - Start here: `/genos:setup`
  - Your day: `/genos:catchup`, `/genos:wrapup`, `/genos:weekly-review`, `/genos:triage`, `/genos:unread-summary`,
    `/genos:comments-waiting-on-me`
  - Plans and tasks: `/genos:plan-project`, `/genos:create-task`, `/genos:tidy-board`, `/genos:handoff`
  - Writing things down: `/genos:record-decision`, `/genos:meeting-notes`, `/genos:write-summary`,
    `/genos:write-html-summary`, `/genos:html-page`, `/genos:dashboard-page`

The plugin is text and a connector only: nothing in it runs on your computer by itself.

## What you need

A Genos account on a plan that includes the connector: **Core or above**. The first month of Core is free for new
users. Sign up at <https://genosai.dev>.

## First steps

1. When Claude asks, sign in to Genos. Genos shows its own approval page, which names the app and the permissions it
   asks for.
2. Run `/genos:setup`. It checks the connection and gives you a first catch-up.
3. Ask for something: "Catch me up on my Genos tasks", or "Plan the website launch in Genos".

## What it reads and sends

When Claude uses a Genos tool, your request and the data that request needs go to Genos, which runs it with your own
permissions. The plugin does not read or write files on your computer, stores nothing and sends nothing anywhere else.

## Good to know

Genos does not show a confirmation card for changes made through this connector. The skills tell Claude to ask you
before a change that cannot be undone or that touches other people, so check what Claude is about to do. Genos marks
each change with the app it came through. You can review or disconnect an app at any time on the Connected apps page
in Genos.

## Privacy and help

- Privacy policy: <https://genosai.dev/privacy>
- Terms: <https://genosai.dev/terms>
- Help: <https://genosai.dev/support>

MIT license.
