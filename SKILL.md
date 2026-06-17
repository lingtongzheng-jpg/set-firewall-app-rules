---
name: firewall-block-apps
description: Automate Windows Firewall application rules for every executable in a folder. Use when the user asks to block or allow inbound/outbound network access for all .exe files under a directory, especially requests like "set inbound and outbound rules", "block connections for this folder's exe files", "disable internet access for an app folder", or "add firewall rules for all programs in a path".
---

# Firewall Block Apps

## Workflow

Use `scripts/set-firewall-app-rules.ps1` instead of rewriting firewall PowerShell by hand.

1. Confirm the target folder exists and enumerate `*.exe` recursively unless the user asks for non-recursive behavior.
2. Run the script with the target folder. The default action is `Block`, the default directions are both `Inbound` and `Outbound`, and the default profiles are `Any`.
3. Request elevation when needed. Creating or changing Windows Firewall rules requires administrator rights.
4. Read the log and, when possible, run a verification pass in an elevated PowerShell session.
5. Tell the user how many programs were found, how many rules were created or confirmed, and where the log was written.

## Script Usage

From the skill directory:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\set-firewall-app-rules.ps1" -Folder "C:\Path\To\AppFolder"
```

Common options:

```powershell
-Folder "C:\Path\To\AppFolder"       # Required target folder
-Action Block                        # Block or Allow; default Block
-Direction Both                      # Both, Inbound, or Outbound; default Both
-Profile Any                         # Any, Domain, Private, or Public; default Any
-NoRecurse                           # Only process exe files directly in the folder
-VerifyOnly                          # Do not create rules; report matching rules
-LogPath "D:\AI Project\firewall.log" # Optional explicit log path
```

## Notes

- Match and verify rules by full program path, not only by executable name. Duplicate names such as `Compat.exe` can exist in different subfolders.
- Prefer idempotent behavior: if a matching rule already exists, enable it and count it as confirmed instead of creating duplicates.
- Use descriptive rule names beginning with `Codex Firewall Apps` so they are easy to find later.
