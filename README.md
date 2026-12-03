# SOLIDWORKS RealView Graphics on Mac

Experimental Windows registry workarounds for SOLIDWORKS running under UTM or Parallels Desktop.

## Usage

Download or clone the repository and keep the scripts together in the same directory. The two platform entry points use `RealView-Core.ps1` locally; downloading only an entry script is no longer sufficient.

Open a part in SOLIDWORKS to populate its current graphics record, then close SOLIDWORKS. In Windows PowerShell 5.1, run diagnostics for your VM:

```powershell
.\UTM-RealView.ps1
.\Parallels-RealView.ps1
```

Run only the entry point for your virtualization platform. If the reported graphics identifiers and proposed changes are correct, apply the workaround using the corresponding command:

```powershell
.\UTM-RealView.ps1 -Apply
.\Parallels-RealView.ps1 -Apply
```

The script exports the existing AllowList registry key to `%USERPROFILE%\RealView-Backups\` before writing and verifies the registry values after writing. It attempts to roll back changes if a write fails. Restart SOLIDWORKS, open a part and test RealView; verified registry writes do not guarantee that rendering works.

## Implementation

- `UTM-RealView.ps1` and `Parallels-RealView.ps1`: platform-specific entry points.
- `RealView-Core.ps1`: shared diagnostics, platform validation, backup, registry writes, verification and rollback.

The scripts default to read-only diagnostics. The shared core retains the original platform-specific validation rules.
