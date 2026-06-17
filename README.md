# Firewall Block Apps

Codex skill for creating Windows Firewall application rules for every `.exe` file under a folder.

By default, the bundled script recursively finds executables and creates both inbound and outbound `Block` rules. It is idempotent: existing matching rules are enabled and counted instead of duplicated.

## Usage

From the skill directory:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\set-firewall-app-rules.ps1" -Folder "C:\Path\To\AppFolder"
```

Create outbound-only block rules:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\set-firewall-app-rules.ps1" -Folder "C:\Path\To\AppFolder" -Direction Outbound
```

Verify existing rules without changing firewall state:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\set-firewall-app-rules.ps1" -Folder "C:\Path\To\AppFolder" -VerifyOnly
```

Creating or changing firewall rules requires an elevated PowerShell session.

## Options

- `-Folder`: Required target folder.
- `-Action`: `Block` or `Allow`; default is `Block`.
- `-Direction`: `Both`, `Inbound`, or `Outbound`; default is `Both`.
- `-Profile`: `Any`, `Domain`, `Private`, or `Public`; default is `Any`.
- `-NoRecurse`: Only process `.exe` files directly in the folder.
- `-VerifyOnly`: Report matching enabled rules without creating or changing rules.
- `-LogPath`: Optional explicit log path.
