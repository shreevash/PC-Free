# DroidDesk Automation

A safe GitHub-to-Termux control bridge for the existing DroidDesk installation.

## What this bootstrap does
- Polls a small JSON task file from the phone's local Termux agent.
- Supports fixed allow-listed actions only; it never executes shell text from GitHub.
- Adds two voice phrases: **“ChatGPT start”** and **“ChatGPT stop”**.
- “ChatGPT start” starts the local GitHub task poller and opens the ChatGPT Android app.
- “ChatGPT stop” invokes a local emergency script that stops the task poller, requests the existing Linux desktop shutdown, and returns Android to Home. The small voice controller stays available so a later “ChatGPT start” can work; stop it completely with `bash ~/stop-droiddesk-voice.sh`.
- The emergency script does not depend on Accessibility or GitHub connectivity. The voice controller uses Android speech recognition and therefore needs microphone access; it is not a hidden always-on wake-word service.

## Safety and Android limitations
- The stop path is local; it does not require Accessibility to be working.
- Android does not let an ordinary app silently disable an Accessibility service or force-stop another app. If Accessibility itself is misbehaving, use Android Settings to turn that service off; the voice stop command instead stops this automation and returns Home.
- Voice recognition uses Termux:API's speech-recognition activity. It may bring up Android's speech UI for each listening cycle; it is not an always-on, hidden wake-word service.
- Microphone permission and the separate Termux:API Android companion app are required. Keep VNC/SSH disabled.

## Manual emergency fallback
From Termux, run:
```bash
bash ~/bin/droiddesk-emergency-stop.sh
```

## Voice controls
After setup, the listener can be started/stopped with:
```bash
bash ~/start-droiddesk-voice.sh
bash ~/stop-droiddesk-voice.sh
```
