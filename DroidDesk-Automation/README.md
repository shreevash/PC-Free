# DroidDesk Automation

A safe GitHub-to-Termux control bridge for the existing DroidDesk installation.

## Included
- Local Termux poller that reads a JSON task manifest from this repository.
- Strict allow-list: `none`, `status`, `start_desktop`, `stop_desktop`.
- GitHub Actions validation for the manifest and shell syntax.
- One-command installer that installs the poller and creates start/stop helpers.

## Install on the phone
After this pull request is merged into `main`, run this single command in the normal Termux prompt (not inside Ubuntu):

```bash
curl -fsSL https://raw.githubusercontent.com/shreevash/PC-Free/main/DroidDesk-Automation/agent/install-termux.sh -o ~/install-droiddesk-automation.sh && bash ~/install-droiddesk-automation.sh
```

Start the local agent:

```bash
bash ~/start-droiddesk-automation.sh
```

Stop it:

```bash
bash ~/stop-droiddesk-automation.sh
```

Logs:

```bash
tail -n 60 ~/droiddesk-agent-loop.log
```

The poller checks GitHub every 60 seconds. Android may pause background processes due to battery optimization; keep Termux allowed to run in the background. It does not install Ubuntu/XFCE again.

## Send a task
Edit `DroidDesk-Automation/control/task.json` on `main` and change both `task_id` and `action`. Example:

```json
{
  "task_id": "desktop-status-001",
  "action": "status"
}
```

Allowed actions:
- `none`
- `status`
- `start_desktop`
- `stop_desktop`

Only these two JSON fields are accepted. The agent never accepts shell commands, URLs, or arbitrary scripts from the task file.

## Security and limitations
- No public SSH, VNC, remote shell, or device credentials.
- Keep VNC disabled.
- GitHub Actions validates repository files; it cannot itself operate the Android device.
- The phone must run the local Termux agent and have internet access for polling.
- A task is processed once per unique `task_id`. Change the ID for each new task.
