# Placeholder promo posters

Six posters in `assets/images/` are **placeholders**, drawn from the Camalig city seal and the
Camalig palette (owner, 2026-12-01). They replaced the inherited Esperanza art, which showed
Esperanza's seal, its town hall and its mayor.

| File | Where it shows |
|---|---|
| `Home_Banner.png` | Pop-up after entering Home |
| `Dokyu Tab.png`, `Tulong Tab.png`, `Balita Tab.png`, `Balita tab_Events.png` | Pop-up on first opening each tab |
| `Emergency.png` | Declared and shipped, not shown (see `root_shell.dart`) |

They carry no "placeholder" label (owner, 2026-12-02: no dev notes in the demo), so keep
this list as the record of which posters are stand-ins. Replace them with the LGU's approved
artwork when it exists, at the same 2:3 portrait size (1024 × 1536).

They contain no people, officials, phone numbers or slogans: nothing that could be mistaken
for an official statement of the Municipality.

## Regenerating

Windows only: `System.Drawing`, Segoe UI and Segoe Fluent Icons.

```powershell
powershell -NoProfile -File tool\placeholder_posters\posters.ps1            # overwrites assets/images/
powershell -NoProfile -File tool\placeholder_posters\posters.ps1 -OutDir C:\temp\posters
```

- `posters.ps1` holds the copy and the icons for each poster.
- `PosterTool.cs` holds the layout.
- `camalig-seal-source.png` is the full-resolution seal with its outer white removed. It is a
  build-time source only and is not declared in `pubspec.yaml`.
