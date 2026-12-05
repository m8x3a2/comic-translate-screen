# The Screen Translator in short

Translates games, sites, videos with subtitles and manga over the screen. Turn it on in
Settings → Screen with "Turn on" (or `comic_translate.exe --screen`); a ball appears at the edge.

## The ball and its menu

Click the ball for the menu, double click for the whole screen, hold for the original, drag to move it.
While a frame is chosen, a bar at the top tells what to do and has "Cancel" (Esc and the right button cancel too).
The menu has "Whole screen", "Area", "Several frames", "Watch", "Again", "Clear all". Below them the
OCR line tells what reads the screen ("OCR: PP-OCR", "From picture: Own server · model"). The full
names of the model and the connection are in its hint; a click opens Screen → Recognition.

The screen's settings are in tabs: "Main" (on, the mode, the translation), "Plate" (its look),
"Display and touches" (where translations appear and what a touch does), "Frames", "Reading",
"Keys and the ball", "Frame sets", "History".

**Translation profiles.** In Settings → Profiles and templates a translator and a reader are saved
under a name ("My key", "DeepSeek"). The saved profiles are a row in the ball's menu: one tap switches
both the translator and the reader. With the screen's own settings a profile changes the screen
alone; working as in the editor, the editor's settings (the same list is beside the translator in the
editor). The keys are not in a profile and stay where they are.

**Your own area for "the whole screen".** The "Whole screen" tile in the ball's menu has ✎ in its
corner: draw what to take as the whole screen (a game's window without the browser's bar, or without
the phone's icons), and "Whole screen" takes only that area. A phone keeps one area upright and one
on its side. × beside it resets it; it is also seen and reset in Screen → Frames → The area of "the
whole screen". There, on Android, "Without the status bar and the bottom bar" (off): with no area of
yours, "the whole screen" leaves out the clock, the battery and the icons.

## On Android

It is turned on with the same button (the translate icon at the top). The first time, Android asks
you to allow the program "Display over other apps": turn it on in the settings that open, come back
and press the button again. Then each time it is turned on, Android asks whether the screen may be
recorded: without that the Translator cannot see what to translate. While it runs, a notification
stays in the shade; its "Stop" turns the Translator off.

Once on, the program steps back and the ball floats over everything. All works as on a computer, by
finger: a tap opens the menu, a double tap translates the whole screen, a held press shows the
original, a drag moves the ball. Draw a frame with a finger. To leave choosing a frame:
"Cancel" on the bar at the top, a tap without drawing, Back or a volume key; left untouched for a
minute and a half, it closes by itself. A phone has no hot keys. While the screen is pictured, the
translations hide for a moment (a phone cannot keep them out of the picture only).

What a touch on a translation does — the screen setting "A touch on a translation": "A tap takes it
away"; "A swipe up takes it away, a press held shows the original" (while the finger is held the
translation is hidden and the original shows; let go and it is back); "Anywhere on the screen: held
— the original of all, swipe up — all away" (handy with the phone in one hand; the game gets no
touches meanwhile); "Goes through to the app below" (translations are then a little see-through:
that is how Android lets touches through).
Holding the ball shows the original under all translations at once.

## From the picture or OCR + translation

- **From picture · 1 request** — the picture of the frame goes to the model that sees pictures and it
  returns the translation at once: one request over the network, no separate OCR or translator. It needs
  the engine "Model by key: OpenRouter" or "Model by key: own server" and a model that sees pictures.
- **OCR + translation** — first the OCR reads the text, then the screen's translator translates it.
- **Translation only, no original** — the model writes only the translation: shorter and cheaper, but
  there is no original in the window or the history.

All of it is set in Screen → Recognition, apart from Comics; the connections of "Own server" and the
keys are shared. The language of the text is one setting of the screen, in Screen → Main.

## As in the editor or own settings

- **As in the editor** — the screen reads and translates with the editor's settings: finding text, the
  OCR and its model, the level, the preparation, the check of lines, the language and the translator with
  the offline level. "The screen works with" sums it up at the top of Screen → Main and Screen → Recognition.
- **Own settings for the screen** — its own finding of text, OCR, level, language and translator; they
  do not change the editor's. "Copy the editor's settings" is a starting point, "Back to “As in the
  editor”" follows the editor again.
- The offline translator at "Low" (OPUS-MT) translates only English ↔ Russian; Japanese needs "Medium"
  or higher.

## Frame as one text and Merge frames

- **Frame as one text** — how much of the frame is read: everything in it is one text with one
  translation. With "From picture" the frame goes whole to the model, no lines are looked for (good
  for vertical manga).
- **Merge frames** — several frames drawn at once (or a set) go in one request. A model takes a
  limited number of pictures in one request ("Pictures in one request"); more go in the next one.

## Over the text or in a window

- **Over the text** — the plate of the translation covers the original. For the plate alone, switch
  off "Buttons over each frame (✥ / ⤢ / eye / ⟳ / ×)" and "Outline the frame being read".
- **In a window** — draw a frame in one place, the translation shows in a window elsewhere. The window
  moves by its top bar, stretches by its corner and remembers its place. ✥ on the frame's buttons moves
  the source frame; "Watch" reads that one.

Both are switched in the ball's menu and in Screen → Display and touches → Where translations appear.

## Simple and Advanced modes

In either view, open "How translations look" to adjust the plate colour and opacity and the text
colour and size. Each colour has presets and a "Palette" button with a hue control and a HEX field.
In the ball menu, under "Over the text / In a window", choose "Simple" to hide frame buttons and
highlighting. "Advanced" turns both on immediately, including
for frames already open. You can also change either setting on its own. Long translations wrap
and shrink as needed to fit the plate or window.

**Changing frames** (in "Advanced"). While several frames are chosen, a frame drawn can be moved
(drag inside it), stretched by a corner and taken away by its ×; ← and → on the bar step back and
forth. A frame already translated is changed with ⤢ on its buttons: it opens the same way and is read
again after "Translate". In "Simple" frames are only drawn, as before.

## Why there is no translation

The short reason shows in the menu and over the frame; "Details" opens Screen → History:

- the picture is all one colour — an empty picture (protected video, exclusive full screen);
- the detector found no text — choose "Comics and manga", or "From picture" with "Frame as one text";
- the model found no text in the frame — its answer to the whole frame was empty;
- the model returned no translation — with "Translation only" no original was asked for;
- text read, no translation; the translation is the same as the text — check the language of the text;
- a request failed — the error is in the menu.

What was sent and what the server answered: the request history in Screen → Recognition.

## Settings changed while it works

A new model, connection, language, way of translating or answer format works from the next reading:
no request goes by itself. "Again" reads the frames at once; a watched frame does when its text
changes. An answer to a request begun earlier never replaces a newer one.
