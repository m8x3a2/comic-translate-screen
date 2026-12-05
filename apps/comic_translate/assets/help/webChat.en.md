# Chat site in a browser: in short

The program asks the chat of a site (first of all Google's AI Mode) itself, in a browser window,
and takes the answer: no key, no copying. It reads (the "Chat site in a browser" OCR) and
translates.

## Getting started

1. Settings → Recognition or Translation → "Chat site in a browser".
2. Choose the site and the browser:
   - **The program's browser window**: a window of its own, with the profiles "Mine" (stays signed in) and "Clean";
   - **My Chrome or Edge (extension)**: your browser, signed in as you are (below).
3. "Open the browser window". Under the button you see which site opens and how it goes: "Loading…",
   "The page opened", "Sign in" or "Could not open". If the site asks about cookies or for a check,
   answer once in the window. It did not open: "Load again", or "Open in my usual browser" (does the
   site open at all?).
4. Translate as usual. On the first request the program asks whether it may send to the site.

## Working in a chat already open

Turn on "Continue in the open chat" to ready the chat yourself: open the browser window, sign in,
choose the mode, send your own prompt if you like. Then the program sends its questions into that
same chat and takes the answers, without opening the page anew ("Send again" too). The recipe's
start page opens only when the window shows another site.

The instruction for translating goes into such a chat once; then only a short "the same rules" and
the labelled lines. When the chat answers the short message with no translations (a new chat, say),
the program asks again with the whole instruction by itself. Other languages, own instructions or
context: the whole instruction goes again.

On Windows the browser window is hidden by default while it works (moved past the edge of the screen,
its page goes on working); it comes to the front by itself for a check or a sign-in. To watch what goes
on, turn "Hide the window while it works" off. To see what the site shows
now: "Open the browser window" (the page is not loaded again), or "Chat site window" in the Screen
Translator's ball menu.

## Several pages in one message

For the chat to keep the names and the story of a chapter, the chat site translator has "Pages in one
message" (up to 4). "Translate all" first reads the whole chapter, then translates it that many pages at a time: neighbouring pages go in one message; each line carries a label like
02-005 (page 2, bubble 5). With "Send the page image" the pictures of all these pages go along: the site
must take several pictures in a message. Reading through a chat site already sends pages together until
a message has "Bubbles in one message". With "Continue in the open chat" the whole chapter goes into one
chat.

## On Android

The browser window on a phone is the system's WebView (the engine of Chrome). The "Mine" and
"Clean" profiles are the same, and "Mine" keeps your sign-in. A phone has no extension, so there
is no browser to choose.

- While the program works the window is hidden, and the page keeps working. When the site asks for
  a check or a sign-in, the window comes up over the game or app by itself. To see what the site
  shows now, use "Chat site window" in the ball's menu or "Open the browser window" in the
  settings.
- The bar at the top has "←" (back on the site), "↻" (reload), "Hide" (the page stays open) and
  "✕" (close the window). The system's Back goes back on the site too, and hides the window on
  its first page.
- The window comes up over other apps only when the program may draw over them ("Display over
  other apps", the ball needs it too). Without it the window shows inside the program only.
- Signing in with Google inside the window usually does not work: sign in with an e-mail or a
  phone number.
- If it says the WebView is too old, update "Android System WebView" (or Chrome) in Google Play.
- A phone has no developer tools: recipes are easier to make on a computer. Choose the recipe
  file with "Choose file…" or bring it along with the settings.

## When the site asks for something

The window comes to the front with a note in its corner. Pass the check in the window and the
translation goes on by itself (or "Continue"; "Cancel" stops). If the check came after the message
was sent, the program does not send it again by itself: "Wait for the answer" or "Send again".

## Signing in to the site

Sign in right in the program's browser window, as on any site: by e-mail or phone. The profile
"Mine" stays signed in between runs (as a usual browser does); "Clean" is wiped by a button. Google does
not let one sign in inside a program's window, so for a site that signs in only through Google
choose "My Chrome or Edge": you are signed in there already. AI Mode needs no sign-in.

### Carrying the sign-in (cookies)

- Computer to phone, all at once: Settings → "Export and import", tick "Sign-ins on chat sites" (off
  at first), choose the sites, set a password. The import tells for each site whether you are signed
  in again or must sign in anew; the settings and recipes come either way. Never in a file "to give
  to someone else".
- One site: Settings → "Chat sites" → "Sign-in on the sites": "Copy the sign-in" on one device,
  "Paste the sign-in…" on the other.
- From your own browser: Cookie-Editor's Export → JSON on the site's page, pasted into "Paste the
  sign-in…". Protected (HttpOnly) cookies go as they are.

From a phone a sign-in goes without its cookies (Android does not tell their protection and reach),
only the site's storage; pasting a sign-in on a phone works fully. Many sites need no more (DeepSeek
among them); a site that keeps its sign-in in cookies may ask to sign in again after a carry from the
phone. From the computer to the phone a sign-in goes whole.

A sign-in is the access to your account: never send the copied text to anyone.

## Your own Chrome or Edge

"Extension folder" → in the browser `chrome://extensions` (or `edge://extensions`), "Developer
mode", "Load unpacked" → this folder → click the extension's icon and enter the code shown in the
settings. "New code" lets the connected extension go. The extension opens a new site only after
"Allow" in its window.

## If you are stuck

"Copy diagnostics for an AI" (under "Open the browser window") copies a ready request and short
diagnostics: the site, the browser, where opening stopped and why. Paste it into any chat AI: it
tells the next step. The diagnostics hold no sign-in data, no address queries, no conversation.
While a translation runs in the window, "Open the browser window" only brings it to front: the page
stays, you watch the message go and the answer come.

## Chat sites: the library of recipes

Your own recipes live in one library: Settings → "Chat sites" (on the comics' side and the screen's;
in a chat site's settings, "Chat sites…"). A recipe added once is chosen in the "Recipe" list
everywhere: the comics' and the screen's translation and recognition. The screen "As in the editor"
takes the editor's recipe; with its own settings choose any from the same list.

- "Paste a recipe…": the JSON or an AI's whole answer; the program finds the recipe, checks it, shows
  its name, site and whether it takes pictures; give it a name and save.
- "Choose file…": the same for a `.ctsrecipe.json` file (a copy goes into the library).
- "Add a site…": a name and the chat's address; a simple recipe that finds the field, the button
  and the answer by itself.

Recipes are grouped by sites. A site has a name and the chat's address; its menu (⋯) holds "New
recipe…", "Rename the site", "Change the address…" (the site's recipes move with it) and "Delete the
site". A recipe has "Edit…" (an editor: name, address, an "Accepts pictures" box, the steps' JSON for
those who know it; ticking the box adds the step that attaches the picture, unticking it leaves the step
in the JSON: a text request has no picture, so the step is skipped), "Rename", "Replace the recipe…" and
"Delete"; where it is chosen is shown.

The full way for a site of your own: open its address above "Record what I do", record readying the
chat and one usual question, "Stop", "Copy the package for an AI with the recording", paste it into
a chat with an AI and say what the recipe must do; paste its answer with "Paste a recipe…", name it,
then "Check: ask the site" (and "Check with a picture" for a recipe that takes pictures: a text check
does not check pictures).

## Recipes by a link

"Recipes by a link…" (Settings → Chat sites) installs recipes from one address: a list of recipes, a
recipe file or a GitHub page of a repository. "Update" takes what changed there. A recipe you changed
here is not touched by an update (the program says so), one you deleted is not brought back. "Forget the
link" keeps the recipes in the library. A recipe sends only where you allow: the program asks for each
site before the first sending.

To share your recipes, put a `cts-recipes.json` beside them:

```json
{"name": "My chats", "recipes": ["deepseek.ctsrecipe.json", "other.ctsrecipe.json"]}
```

The addresses of the list are relative to it (or whole, https). For a repository on GitHub its page is
enough: the program reads the `cts-recipes.json` at its root.

## Your own site: your own recipe

A recipe is a file by which the program finds the field, the button and the answer on a site. For
your own site the easiest way is to **record what you do** (the program's browser window only):

1. Write your site's address in the field above "Record my actions" and press "Open".
2. "Record my actions". In the window ready the chat once (for example, choose its AI mode), then
   "Now a usual question" and ask one question as always: type and send.
3. "Stop". The program shows a draft recipe: which fields and buttons you used (what you typed is
   not kept). The readying goes into `setup`: done once on a fresh page, skipped in a chat kept open.
4. "Save to the recipes folder": the program asks for a name (one site can keep several:
   "DeepSeek — translation", "DeepSeek — with search"), then "Use this recipe". Which recipe works
   now is shown above "Open the browser window"; a ready file is chosen there with "Choose a file…"
   (the file is checked first; one that does not fit leaves the choice as it was). It does not
   work: "Copy the package for an AI, with the recording" and ask any chat AI to finish the recipe.
5. "Open the browser window", then "Check: ask the site". It fails: "Copy the package for an AI"
   (without the recording now) and give it to the AI, best in the same chat. The package has how this
   check went step by step (which step was done and how, what it waited for, where it stopped) and what
   the page offers now. Paste the fixed recipe with "Replace the recipe…" in the recipe's menu
   (Settings → Chat sites) and check again. Repeat until the check passes; one or two rounds are
   usually enough.

Only clicks on buttons and links are recorded: clicks on the question's or the answer's text, and
the names of links and list items (your past chats' titles may be there) are not kept. Reading the
screen (OCR) needs a recipe that takes pictures: a recipe of text alone fits only as the translator.

Or by hand:

1. Save the template as `my_chat.ctsrecipe.json` and fill in `id` (Latin letters), `name`, `start`
   (the address of the chat page) and `domains` (the site itself):

```json
{
  "format": "cts-web-recipe", "version": 1,
  "id": "my_chat", "name": "My chat",
  "start": "https://chat.example.com/",
  "domains": ["chat.example.com"],
  "steps": [
    {"do": "waitFor", "for": ["auto:input"], "timeoutS": 40},
    {"do": "type", "into": ["auto:input"]},
    {"do": "send", "click": ["auto:send"], "press": "Enter"},
    {"do": "wait", "busy": ["aria:Stop generating", "aria:Stop"], "stableMs": 3000, "minMs": 2000},
    {"do": "read", "from": ["auto:answer"]}
  ]
}
```

2. "Choose a file…" in the chat site's settings (or write the path into "Own recipe file" under
   "More settings").
3. "Open the browser window", then "Check: ask the site". "The site answered: …": done.
4. It did not work: "Developer tools (F12)" (the F12 key does not work in the program's window),
   right-click the field, the button or the
   answer → "Inspect" and write a hint: `placeholder:the field's hint`, `aria:the button's name` or
   `css:a selector`. Several, separated by commas, are tried in order.
5. Or "Copy the package for an AI" right after the failure and ask any chat AI to fix the recipe:
   the package tells everything about the format.
6. To share a recipe: "Settings → Export and import" → "Chat site recipes" (the whole library with
   its sites, and the recipes chosen in the editor and on the screen). Sign-ins are a box of their own,
   "Sign-ins on chat sites", under the password.

When the Screen Translator reads through a chat site and the recipe chosen takes no pictures, the
reading line of the ball's menu tells so at once, before a picture is taken: choose a recipe that
does, or a local OCR. To switch between ways of translating (your key, DeepSeek…), use profiles:
Settings → Profiles and templates.

## If the site changed

A recipe stopped working (the site changed): the same round as step 5 above.

1. "Open the browser window" (sign in if the site asks), then "Check: ask the site".
2. "Copy the package for an AI" (or "Save the package to a file" to attach it to a chat) and give it
   to any chat AI. It has how recipes are written, the recipe, its last run step by step and what the
   page offers now; no text of your conversations.
3. Paste the AI's answer with "Replace the recipe…" in the recipe's menu (Settings → Chat sites) and
   check again.

A recipe of the program itself is not replaced so: paste the fixed one as a new one ("Paste a
recipe…") and choose it in the chat site's settings. Or (on Windows) put the fixed file with the same
`id` into the "Recipes folder": it works instead of the program's.

More: `docs/WEB_CHAT.ru.md` in the program's repository.
