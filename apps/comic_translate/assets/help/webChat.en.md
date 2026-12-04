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

## When the site asks for something

The window comes to the front with a note in its corner. Pass the check in the window and the
translation goes on by itself (or "Continue"; "Cancel" stops). If the check came after the message
was sent, the program does not send it again by itself: "Wait for the answer" or "Send again".

## Signing in to the site

Sign in right in the program's browser window, as on any site: by e-mail or phone. Google does
not let one sign in inside a program's window, so for a site that signs in only through Google
choose "My Chrome or Edge": you are signed in there already. AI Mode needs no sign-in.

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

## Your own site: your own recipe

A recipe is a file by which the program finds the field, the button and the answer on a site. For
your own site:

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

2. "Own recipe file" in the chat site's settings: choose this file.
3. "Open the browser window", then "Check: ask the site". "The site answered: …": done.
4. It did not work: in the browser window press F12, right-click the field, the button or the
   answer → "Inspect" and write a hint: `placeholder:the field's hint`, `aria:the button's name` or
   `css:a selector`. Several, separated by commas, are tried in order.
5. Or "Copy the package for an AI" right after the failure and ask any chat AI to fix the recipe:
   the package tells everything about the format.
6. To share a recipe: "Settings → Export and import" → "Chat site recipes".

## If the site changed

"Open the browser window" (F12: developer tools), then "Copy the package for an AI" or "Save the
package to a file": paste the package into any chat AI and ask it to fix the recipe. Put the fixed
file into the "Recipes folder".

More: `docs/WEB_CHAT.ru.md` in the program's repository.
