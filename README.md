# CyberOps Policy Framework

Versioned desktop policy for a Windows administration lab. Use only on authorized, standalone test machines.

| File | Purpose |
| --- | --- |
| version.txt | Active release number. Start at 1 and switch to 2 after the three baseline captures. |
| wall-1.png | Teal baseline, 1920 × 1080 |
| wall-2.png | Amber update, 1920 × 1080 |
| Set-ClientPolicy.ps1 | Desktop updater and separate, interactive account setup |

The course package contains the reviewed client, evidence tools and rollback instructions. The listener checks the published script against the local copy before applying a release. Keep it in a normal user session. Account setup requires explicit approval, changes machine-wide password settings and creates a disabled standard user. Never commit passwords, computer details or lab evidence.
