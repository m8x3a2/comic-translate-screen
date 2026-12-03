# Chat site in a browser: in short

The program asks the chat of a site (first of all Google's AI Mode) itself, in a browser window,
and takes the answer: no key, no copying. It reads (the "Chat site in a browser" OCR) and
translates.

## Getting started

1. Settings → Recognition or Translation → "Chat site in a browser".
2. Choose the site and the browser:
   - **The program's browser window**: a window of its own, with the profiles "Mine" (stays signed in) and "Clean";
   - **My Chrome or Edge (extension)**: your browser, signed in as you are (below).
3. "Open the browser window": look at the site. If it asks about cookies or for a check, answer once.
4. Translate as usual. On the first request the program asks whether it may send to the site.

## When the site asks for something

The window comes to the front with a note in its corner. Pass the check in the window and the
translation goes on by itself (or "Continue"; "Cancel" stops). If the check came after the message
was sent, the program does not send it again by itself: "Wait for the answer" or "Send again".

## A site that signs in only through Google

Google does not let one sign in inside a program's window. Sign in to the site in your usual
browser and click "Transfer the sign-in…": paste the cookie export of the Cookie-Editor
extension ("Export" → JSON), or the value the recipe names (DeepSeek: `userToken` from F12 →
Application → Local Storage). The sign-in goes only into the profile of the program's window,
for this site only. It is like the password of your account: never send it to anyone.

## Your own Chrome or Edge

"Extension folder" → in the browser `chrome://extensions` (or `edge://extensions`), "Developer
mode", "Load unpacked" → this folder → click the extension's icon and enter the code shown in the
settings. "New code" lets the connected extension go. The extension opens a new site only after
"Allow" in its window.

## If the site changed

"Open the browser window" (F12: developer tools), then "Copy the package for an AI" or "Save the
package to a file": paste the package into any chat AI and ask it to fix the recipe. Put the fixed
file into the "Recipes folder".

More: `docs/WEB_CHAT.ru.md` in the program's repository.
