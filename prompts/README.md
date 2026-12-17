# Handoff specialist Codex

Prompt ini mengikuti [Blueprint](../docs/README.md), [kontrak API](../docs/openapi.json), [rencana eksekusi](../docs/06_HACKING_DAY_TASKS.md) dan [ownership](../AGENTS.md). Tech lead menyiapkan worktree dan mengaktifkan agent setelah fondasi terverifikasi. Semua worktree mengambil commit fondasi yang sama.

| Agent | Branch rencana | Lokasi relatif terhadap `~/.codex/worktrees/` |
| --- | --- | --- |
| [Backend](backend.md) | `codex/makassar-quest-backend` | `mq-backend/makassar-quest` |
| [AI](ai.md) | `codex/makassar-quest-ai` | `mq-ai/makassar-quest` |
| [Flutter](flutter.md) | `codex/makassar-quest-flutter` | `mq-flutter/makassar-quest` |

Baca diff dan status worktree. Kerjakan tugas yang dependensinya terpenuhi. Ajukan perubahan lintas ownership melalui tech lead. Sertakan commit, daftar file, perintah uji beserta hasilnya, blocker dan dependensi yang dibuka untuk agent lain. Gunakan data sintetis dan layanan lokal atau test yang sudah disetujui.
