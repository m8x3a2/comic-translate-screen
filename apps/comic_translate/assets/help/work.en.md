# Work and safety

## How the program keeps your work

A project that has a file saves itself a couple of seconds after every change and after every page of
"Translate all" ("Save projects automatically" in Settings → General → Projects).

Work not yet saved in a project is not lost in a crash either. 5 seconds after the pages are opened the program
copies it, and then copies it as often as chosen in **"Copy unsaved work for a crash"** (a minute by default,
from 15 seconds to 10 minutes). If the program closes by itself (a crash, a hang, the phone unloading it), the
next start asks **"Restore your previous work?"**.

A normal exit removes the copy: it is only for a crash. To keep the work, save it as a project. On a phone a
project is saved in the program's folder and listed under Recent projects; to put a copy elsewhere, use Export.

## Incognito

The folder menu (top left) → **"Incognito"**. The program works as always, with a crossed-out eye by the
folder. When you leave incognito (the eye, or **"Leave incognito"**), what was done meanwhile is removed:

- the pages opened and their copies in the program's folder;
- the history of the translator and of the Screen Translator;
- recent projects and languages;
- the log's lines of that time;
- the copy for a crash.

What you changed on purpose stays: settings, keys, projects you saved and exports. Requests already sent to a
translator over the network cannot be removed by the program: the translator's service keeps them.

Closing the program in incognito leaves it too. After a crash or a hang the next start asks: **"Restore and
stay incognito"** (the work comes back, incognito goes on) or **"Remove all of it"**.

## Memory and progress

The **"Memory (RAM)"** button on the top bar shows how much memory is in use now: its bar turns amber and red
when memory runs short. Its window shows the program's and the whole device's memory, the last 5 minutes as a
line and **"Unload models"**: it tells which model the device cannot take with the tabs and programs that are
open.

When memory is short, turn on **"Unload models before the next step"** (Settings → Models, under the memory):
only one step's network (finding text, reading, translating, cleaning) is in memory, not all of them together.
Slower — the models load again for every page — but the program does not close for lack of memory.

**"Progress"** (the journal button below; on a phone in "More") shows step by step what the program did: which
requests went and how they ended.

## On a phone

- The status bar and the navigation buttons are hidden, as in games; a swipe from the edge shows them for a
  moment. The switch: "Full screen (hide the status bar)" in Settings → General.
- **"Screen turning"** locks the screen upright (the phone's layout) or on its side (the computer's layout).
- There is no right button: a page's menu opens with a long press on the page in the list, or with "⋮" in All
  pages; there a page is removed or ticked for the steps.
- In All pages a page is moved after a long press; a finger just scrolls the grid.
- The tools above the page fold with "☰": the view of the page, Undo and Redo stay.
