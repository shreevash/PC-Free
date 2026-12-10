# DroidDesk Automation

A safe GitHub-to-Termux control bridge for the existing DroidDesk installation.

## What this bootstrap does
- Keeps DroidDesk automation isolated in this repository folder.
- Lets a local Termux agent poll a small JSON task file.
- Supports only three fixed actions: `status`, `start_desktop`, and `stop_desktop`.
- Never downloads or executes shell commands from GitHub.
- Stores the last processed task ID locally to avoid repeating an action.

## Important limits
GitHub Actions cannot directly operate an Android phone. The phone must run the local agent, and Termux must remain available for polling. This bridge does not expose SSH, VNC, a public shell, or device credentials. Keep VNC disabled.

## Install on the phone
After reviewing the files, run the single installer command shown in the project instructions (to be added in the next implementation step). The installer will use the existing `~/start-x11.sh` and `~/stop-linux.sh` scripts; it will not reinstall Ubuntu or XFCE.

## Task control
Edit `DroidDesk-Automation/control/task.json` on the default branch:
- `action`: `none`, `status`, `start_desktop`, or `stop_desktop`
- `task_id`: increase/change this value for every new task

Only the fixed action names are accepted. Do not add command or shell fields.
