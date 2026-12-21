# Why agents need a different machine

We ran coding agents on normal laptops, desktops and servers for months. Then we
read their logs to find out what slowed them down. The models were seldom the
problem. The machine was.

A normal computer expects a person in front of it. The person types passwords,
clicks prompts, opens the lid and looks at the screen. An agent works at 3 a.m.
with nobody there.

## What goes wrong, and what t3os does

| On a normal computer | On t3os |
|---|---|
| A tool is missing. The agent uses a worse one, or skips the step, and may not tell you. | Many dev tools are there from the start. The agents get a note: if a tool is missing, install it. |
| `sudo` asks for a password. The agent gives up. | `sudo` needs no password. |
| The machine has no screen, or the agent cannot find it. It changes an app that it never sees. | Each agent session gets a private screen on demand, with tools to look, click and type. You can watch and take over. |
| Two agents share one screen and move the same mouse. | Each session has its own screen, mouse and keyboard. |
| The laptop goes to sleep and the work stops. | Sleep is off. |
| The machine crashes at night and waits for a person. | It restarts after a crash or a hang. The disk asks for no password, and T3 Code starts without a login. |
| Each task has its own copy of the project. The copies fill the disk. | Projects, caches and worktrees share one XFS volume. Tools can link files or make copies that share space. T3 Code's data has its own volume, so a full disk does not stop it. |
| `/tmp` is in memory and gets full. | `/tmp` is on the disk. |
| Browsers and Electron apps do not start, because Ubuntu blocks their sandbox. | The block is off. |
| Dev servers fail because the system allows too few watched files. | The limits are higher. |
| A command works on one machine and fails on the next, because the shell or the tools differ. | Every shell is Bash, and plain SSH finds the same tools. |

## The machine is the sandbox

Coding agents ask for permission because they run next to your email and your
photos. On a PC that holds only their work, most of those questions protect
little. But the work stops at a prompt that nobody sees.

t3os moves the border. It is around the PC, not around each command. This is only
safe if you keep private things off the PC. See [Security](security.md).

## What surprised us

**One lost quote can freeze a screen.** An agent sent a Python script to another
machine over SSH. The quotes got lost on the way, and Bash ran the first line:
`import sqlite3, os`. On Linux, `import` can also be a screenshot tool. It took
control of the shared screen and waited for a mouse click that never came. Every
browser on that screen stopped, for days. Now shells start without a screen, so
the same mistake ends with an error message.

**Saving disk space can cost too much.** The first versions compressed the disk
and removed duplicate blocks with VDO. That saved about half of the space. But on
a quiet machine, small safe writes, large writes and Git snapshots took about
three times as long. We removed it.

**Bash does not always read its startup file.** We used `BASH_ENV` to tell each
shell which screen belongs to its agent. Bash skips that file when its input is a
socket, and some agents start Bash in that way. t3os now uses the hook of the
agent as well.

**Mounts break links.** We put caches and projects on one volume, but with a
separate mount for each folder. Hard links do not work across mounts, so package
managers made copies or kept extra stores. Now there are no mounts between them.

## Not solved yet

- **Undo.** There are no snapshots, so there is no way back after a bad change.
- **Servers.** Agents start servers with `nohup` or `&`. These stop too early or
  never stop. t3os has no job manager of its own.
- **A browser that stays signed in.** Each screen gets a new browser profile.

Read [CONTRIBUTING.md](../CONTRIBUTING.md) before you build one of these.
