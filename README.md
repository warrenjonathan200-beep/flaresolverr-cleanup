# FlareSolverr cleanup

Stops [FlareSolverr](https://github.com/FlareSolverr/FlareSolverr) from filling your memory with leftover Chrome processes on Windows.

> **Test version.** The scheduled-task way has been used on one real server. Restarting a service, and closing only old Chromes, are new and untested.

On Windows, FlareSolverr can leave hidden Chrome processes behind until memory runs out. This checks every 15 minutes and after Windows starts. When there are more than 60 processes, or they use more than about 3 GB, it closes them.

It was made after a home server ended up with 642 leftover processes that had asked for about 25 GB between them.

## Install

Press **Code > Download ZIP** above and extract it, then:

1. Start FlareSolverr the way you normally do.
2. Double-click `install.bat` and allow it.

It does the first cleanup right away. To remove it, double-click `uninstall.bat`.

## What it does

- **If a scheduled task or service starts FlareSolverr,** it is closed and started again. Anything it is doing at that moment is interrupted.
- **If not,** FlareSolverr stays open and only its Chromes older than 15 minutes are closed.
- Your own Chrome is left alone.
- The log is `C:\Program Files\FlareCleanup\cleanup_log.txt`.

## Change the limits

Open `cleanup.ps1` before you install and edit `MaxProcs` (processes) and `MaxMB` (memory) near the top.

This is not part of the FlareSolverr project.

## Problems or ideas

Open an [issue](../../issues) and say what you did and what happened. Please take out anything private first.

## License

[MIT](LICENSE): free to use, change and share. It comes with no warranty.

Made with [Claude](https://claude.ai).
