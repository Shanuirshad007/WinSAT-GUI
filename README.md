# WinSAT GUI

A graphical front‑end for **WinSAT** (the Windows System Assessment Tool) — the
benchmark behind the old *Windows Experience Index*. It runs the same work as the
`winsat formal` command line, but instead of scrolling text it shows the results
as clean, colour‑coded bar charts that tell you at a glance what's fast and what's
a bottleneck.

![type: Windows desktop app · PowerShell + WPF · no install]()

---

## What it does

* **Run Formal Assessment** — runs `winsat formal`, the complete benchmark
  (processor, memory, graphics, gaming graphics, disk) and shows the six
  **Windows Experience Index** subscores (1.0 – 9.9) plus the **base score**
  (the lowest subscore, exactly how Windows defines it).
* **Visual results** — every result is an animated, colour‑graded bar:
  * 🔴 Poor &nbsp; 🟠 Fair &nbsp; 🟢 Good &nbsp; 💚 Excellent
  * Subscore bars also show a word rating (Poor / Fair / Good / Excellent).
  * Metric bars are longer and greener the faster the hardware is.
* **Live progress** — a progress banner with an elapsed‑time clock and the
  current activity while an assessment runs (no console window in your face).
* **Fresh data only** — the app starts empty and only ever displays results from
  a run you start in the current session. It never shows cached/old scores.
* **Raw output (optional)** — a *Show raw output* checkbox reveals winsat's raw
  text log if you want the gory details or need to troubleshoot.

---

## Requirements / compatibility

This is a **self‑contained script** — there is nothing to install, compile, or
download.

| Requirement | Notes |
|---|---|
| **Windows 10 or Windows 11** | Works out of the box. (Also runs on Windows 7 / 8.1.) |
| **Windows PowerShell 5.1** | Built into every Windows 10/11 install. |
| **.NET Framework** | Built into Windows — provides the WPF user interface. |
| **`winsat.exe`** | Present by default on Windows *client* editions. Windows **Server** does not ship WinSAT unless the Desktop Experience feature is added. |
| **Administrator rights** | Required to run any assessment — WinSAT measures hardware and needs elevation. The launcher requests this for you (UAC prompt). |

So on a normal Windows 10 or 11 PC you can just double‑click and go — no
prerequisites to set up.

---

## Download

Get the files from GitHub: **https://github.com/Shanuirshad007/WinSAT-GUI**

Pick **either** method below.

### Method 1 — Download the ZIP (no tools needed)

1. Open **https://github.com/Shanuirshad007/WinSAT-GUI** in your browser.
2. Click the green **`<> Code`** button, then **Download ZIP**.
3. Open the downloaded `WinSAT-GUI-main.zip` and **Extract All…** to a folder,
   e.g. your Desktop.
4. Open the extracted `WinSAT-GUI-main` folder — you'll find `Run WinSAT GUI.bat`,
   `WinSAT-GUI.ps1`, and `README.md`.

> **Important — unblock the files.** Windows marks files downloaded from the
> internet as "blocked", which can stop the script from running. Right‑click
> **`WinSAT-GUI.ps1`** → **Properties** → tick **Unblock** at the bottom →
> **OK**. (Do the same for the `.bat` if needed.)

Then jump to [How to run](#how-to-run).

### Method 2 — Clone with Git

Requires [Git for Windows](https://git-scm.com/download/win). In a terminal
(PowerShell, Command Prompt, or Git Bash):

```bash
git clone https://github.com/Shanuirshad007/WinSAT-GUI.git
cd WinSAT-GUI
```

That downloads the files into a `WinSAT-GUI` folder in your current directory.
Then jump to [How to run](#how-to-run).

> Files obtained via `git clone` are **not** marked as blocked, so you can skip
> the Unblock step.

---

## How to run

1. Double‑click **`Run WinSAT GUI.bat`**.
2. Approve the **UAC / "Run as administrator"** prompt (WinSAT requires it).
3. Click **Run Formal Assessment** and wait. A full run typically takes one to a
   few minutes.
4. When it finishes, the charts animate in with your results.

> If you launch `WinSAT-GUI.ps1` directly (not via the .bat) without admin
> rights, the app still opens but the assessment button is disabled; click
> **Restart as Administrator** to elevate.

---

## How to read the results

**Windows Experience Index (formal run)** — scores from **1.0 to 9.9**, higher is
better. Windows takes your overall *base score* as the **lowest** of the
subscores, because your slowest component is what holds the system back.

| Subscore | What it measures |
|---|---|
| Processor | Calculations per second (compression / encryption) |
| Memory (RAM) | Memory operations per second (bandwidth) |
| Graphics | Desktop / window‑manager (Aero) performance |
| Gaming graphics | 3D / Direct3D performance |
| Primary disk | Disk data transfer rate |

**Performance metrics** — the raw measurements behind the scores: CPU
compression/encryption (MB/s), memory bandwidth (MB/s), desktop graphics (fps),
video‑memory bandwidth (MB/s), and disk sequential/random read (MB/s).

---

## Notes & limitations

* **Gaming graphics is a fixed value on modern Windows.** Microsoft no longer
  runs the Direct3D test on current Windows 10/11 builds, so WinSAT returns a
  hard‑coded sentinel (**9.9**) for the gaming‑graphics score. That's a WinSAT
  behaviour, not a bug in this app — the app shows whatever WinSAT reports.
* Results are read from each run's own fresh XML output, so the charts always
  reflect the run you just started — never stale data.

---

## Files

| File | Purpose |
|---|---|
| `Run WinSAT GUI.bat` | Launcher — starts the GUI elevated, with no console window. **Start here.** |
| `WinSAT-GUI.ps1` | The application (PowerShell + WPF). |
| `README.md` | This file. |
