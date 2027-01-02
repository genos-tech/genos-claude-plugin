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
- **Small hooks** for Claude Code. They suggest, or bring Claude something from your own Genos. None blocks a tool call;
  one may give Claude one more turn, once per session, to record work.

## What you need

A Genos account on a plan that includes the connector: **Core or above**. The first month of Core is free for new
users. Sign up at <https://genosai.dev>.

## Install

In Claude Code, install it from our own marketplace, in one step:

```
/plugin install genos --marketplace genos-tech/genos-claude-plugin
```

In claude.ai or Claude Desktop, add [the Genos plugin from Claude's directory](https://claude.ai/customize/plugins/id/b148d850-07a6-453e-9d75-ac961d86c1fa%40anthropic-plugin-directory?via=directory).
That is the directory's edition of this plugin: seventeen skills, no hooks, and its setup writes no files. If you cannot
add it from there, upload `genos-claude-plugin.zip` from the latest release instead (Plugins, or Customize then
Plugins; Add, then Upload plugin). Add one or the other, not both.

## First steps

1. Connect Genos and sign in. Genos shows its own approval page, which names the app and the permissions it asks for.
   In Claude Code, run `/mcp`, choose **genos** and sign in.
2. Run `/genos:setup`. It checks the connection. In Claude Code it also shows you the Genos working rules and writes
   them to the memory file you choose, only after your yes.
3. Ask for something: "Catch me up on my Genos tasks", or "Plan the website launch in Genos".

## What runs on your computer

The hooks are short `bash` scripts in `hooks/`. They run only in Claude Code.

| When | What it reads | What it does |
| --- | --- | --- |
| A session starts | Your Claude memory files, only to see whether the Genos rules are there and which version | Adds a short note to Claude's context: use the Genos tools when they are connected. After a plugin update, shows you one line with what is new |
| After `git commit` or `gh pr create` | The command that ran, not its output | Suggests linking the work to its Genos task |
| Claude writes an HTML page outside a git repository | The file's path, and whether it is a whole page | Suggests saving a page made for a person in Genos, once per file and session |
| Claude finishes a turn | This session's transcript on your computer, to count commits, pull requests and changes made in Genos; for the one extra turn also the paths of edited files and the task statuses set | Reminds you to leave a completion comment when a task or a commit is left without one. Once per session, with the Genos rules installed and a Genos connection that can write: if a file change or commit was not written to Genos, or a task is still marked in progress, Claude gets one more turn to record it |

What these four hooks read stays on your computer. Turn them off with `GENOS_HOOKS=off`, in your shell or in the `env`
block of `~/.claude/settings.json`.

Two more hooks ask Genos for data. The first runs once, after you run `/compact` or `/clear` in Claude Code: it reads **your tasks in
progress** (up to eight: id, title, link and the newest comment in one line) through the plugin's own Genos connection
and your own sign-in, and gives them to Claude, so a compacted chat does not lose their statuses. It sends the session id
and the word `compact` or `clear`, nothing you typed. It changes nothing, does not move your catch-up window, and uses
no AI credits. Not signed in, or Genos slow (4 seconds): it is skipped.

The second runs with each prompt. When you have answered a question Claude asked in a Genos task comment, it gives Claude
your answer, and Genos shows "Picked up by Claude" with the time. It sends the session id, never your prompt's text;
after Claude asks a question it also sends that question's words, so the answer goes back to the session that asked. Genos
slow (2 seconds): skipped. Not signed in, or Genos unreachable: Claude Code shows a one-line hook error and your prompt
goes through.

**`GENOS_HOOKS=off` does not stop these two.** Set `"disableAllHooks": true` in your Claude Code settings (it turns off every hook of every plugin), sign out of the
connection (`/mcp`), or uninstall the plugin.

The plugin keeps three facts in its own data folder: the plugin version you last ran, the names of its skills, and the
time of the last version check. It also writes two small files to your temporary folder (a counter, and the paths of
the pages it named), so a reminder is not repeated.

## What it sends, and where

- **To Genos** (`api.genosai.dev`): when Claude uses a Genos tool, your request and the data that request needs. Genos
  runs it with your own permissions. The two hooks above also send the session id (with the word `compact` or `clear`
  after those), and the words of a question Claude has just asked.
- **To GitHub** (`api.github.com`): only if you installed the plugin from our own marketplace
  (`genos-tech/genos-claude-plugin`), one request a day to read the latest version number. It carries no Genos data, no
  account and no version of yours; GitHub sees your IP address, as for any web request. `GENOS_HOOKS=off` or
  `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` turns it off. Installed from anywhere else, the plugin does not make this
  request.

- **To Genos, from Claude Code:** with each request, a short number for the window, so that two of your windows see
  each other on a task. `mcp-headers.sh` makes it when Claude Code connects (it is not a hook): a checksum of the
  Claude Code process's id and start time, and on Linux your computer's boot id. It carries nothing about you or your files.

Nothing else is sent anywhere.

## Good to know

Genos does not show a confirmation card for changes made through this connector. The skills tell Claude to ask you
before a change that cannot be undone or that touches other people, so check what Claude is about to do. Genos marks
each change with the app it came through. Review or disconnect an app at any time in Genos, under
**Settings → Developer → Connected apps**.

Claude can find or create a note folder and file a note in it. Deleting a note or a folder is available only if you
tick "Also allow actions that can't be undone or that change who has access" on the approval page when you connect the app (off by default; to add it later, disconnect the app and connect it again;
it also covers deleting calendar events, milestones and sprints, and sharing notes). A delete takes effect at once and cannot be undone: Genos does not ask a second time, so tick the box only on a connection you want to allow it for.

## Privacy, help and source

- Privacy policy: <https://genosai.dev/privacy>
- Terms: <https://genosai.dev/terms>
- Help: <https://genosai.dev/support>
- Source and releases: <https://github.com/genos-tech/genos-claude-plugin>

MIT license.
