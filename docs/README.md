# The manual

- **As a book (PDF):** [Nova 68 – Manual](https://mrskutt.github.io/Nova68/manual.pdf), built from the chapters every time they change. Each [release](https://github.com/MrSkutt/Nova68/releases) carries its own, `Nova68-<version>-Manual.pdf`.
- **Chapter by chapter:** [manual](manual/README.md).
- **In NovaOS:** the Help app shows the copy on the drive (`HD/system/manual`).

The PDF itself is not kept in the repository: every version of it would stay in the history, and a clone was 590 MB with them. `python3 tools/build_manual.py` builds it here, as `docs/Nova 68 - Manual.pdf`, from the chapters (it prints with Chrome) and copies the chapters to the drive.
