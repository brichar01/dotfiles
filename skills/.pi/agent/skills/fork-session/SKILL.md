---
name: fork-session
description: Fork this pi session into a detached tmux session or a new kitty window as a context-carrying copy. Use when asked to fork, clone, or branch the current session into tmux or another terminal window, to open the same context alongside this one, or to start a parallel agent that inherits this conversation.
---

# Fork the session into tmux

The standard fork is `pi --fork <session id>` started by tmux, in the current
directory. The fork copies the active branch into a new session file with its
own id and the original as parent, leaves this session untouched, and runs
where it was started.

## Session id

The bash tool gets this session's identity in its environment; `!` commands do
not.

```sh
printf '%s\n' "$PI_SESSION_ID" "$PI_SESSION_FILE"
```

`--fork` takes a full or partial id or a session file path. Pick a tmux session
name that says what the fork is for; the fork's own name is not set here.

`--fork` cannot be combined with `--session`, `--continue`, `--resume`, or
`--no-session`. Combine it with `--session-id <id>` to choose the new id.

## Detached tmux session

```sh
tmux new-session -d -s <name> -c "$PWD" "pi --fork $PI_SESSION_ID"
```

## Attached, in a new kitty window

One command, for the user to run: the fork lands in a new window with the tmux
session already attached there.

```sh
kitty --detach -d "$PWD" -T <name> \
  tmux new-session -A -s <name> "pi --fork $PI_SESSION_ID"
```

- `--detach` returns at once; `-d`/`--directory` is the window's working
  directory.
- `-A` is create-or-attach: if the session exists it attaches and the fork does
  not run again. Kill a stale session first when the fork must happen.
- Without `-d` on tmux, `new-session` attaches in the terminal that starts it.
  This agent's shell has no TTY, so that form only works typed by the user.
- `kitty @ launch` needs kitty remote control (`allow_remote_control` plus a
  `listen_on` socket). Without `KITTY_LISTEN_ON` set, use `kitty --detach`.
- `nohup` is not a detach: it ignores SIGHUP, gives no TTY, and cannot carry an
  interactive pi.

## Check it

```sh
tmux ls
tmux list-sessions -F '#{session_name} attached=#{session_attached} cwd=#{pane_current_path}'
tmux capture-pane -p -t <name> | tail -20
ls -t ~/.pi/agent/sessions/*/*.jsonl | head -3
```

The newest session file is the fork; its id follows the timestamp. Sessions
are grouped by working directory, with `/` written as `-`. A healthy fork is
idle at the prompt, footer showing the inherited context.

## Drive it, stop it

```sh
tmux send-keys -t <name> 'text' Enter   # type into the fork
tmux capture-pane -p -t <name> -S -200  # read its last 200 lines
tmux kill-session -t <name>             # stop it
```

The pane runs pi directly, so the session ends when pi exits.

## What the fork does and does not give you

- The fork copies what is on disk at fork time, including the current turn up
  to the last written entry. It inherits the whole branch, so a session near
  its context limit forks near compaction.
- Transcripts do not collide: each fork has its own file and id.
- The pane is another process in the same working tree. Parallel edits hit the
  same files, git index, and test database; use a separate worktree for
  concurrent writes.
- It is interactive, so approvals and questions sit in the pane unanswered
  until someone attaches. For an unattended job whose output comes back here,
  run `pi --fork $PI_SESSION_ID -p "task"` (or `--mode json -p`) and wait on it
  instead.
- tmux warns when `extended-keys` is off. `set -g extended-keys on` and
  `set -g extended-keys-format csi-u` in `~/.tmux.conf` (tmux 3.5+) restore
  modified Enter.
