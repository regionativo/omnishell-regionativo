# Regionativo

A drafting-sheet bar for OmniWM: Anton headlines, mono annotations and flat orange and purple.

## Previews

![bar-left](previews/bar-left.jpg)
![bar-right](previews/bar-right.jpg)

## What it changes

Colours, type and shapes follow one design language, with light and dark palettes.
The bar reads like a drawing's title block. Every status cell is one Anton word in plain ink:
BT, NET, VOL, PWR, MAC. Colour and marks appear only when something needs you. A word is struck
through in orange when it's off (Wi-Fi down, sound muted, Bluetooth off), Bluetooth gets a short
orange rule while a device is connected, the battery shows its charge in small mono figures on
battery power (red at 20% and under), and CPU appears only while it runs hot. Hairline dividers
split the toggles, the system words, Control Center and the clock into cells.

The active workspace is a purple tab standing on the bar's bottom rule, with the focused app marked
by a short orange rule. Its number is misprinted: ink over a slipped cream plate, on an orange
block that sits crooked on the tab. Each number has its own fixed mistake. The other workspaces
step back to muted, slightly tilted numbers with their app icons kept large and bright. Floating
windows sit behind a marker of two overlapping squares. The orange rule only ever means "live";
hovering any cell draws four corner crop marks instead. Every Anton word has one loose letter, set
crooked like a bad piece of type, and always the same one. The clock is set in Anton with an orange
colon and a stamped two-line date, and its loose digit changes every minute.
While the camera or microphone is in use, a CAM / MIC cell lights up in red or orange.
Popouts are square frames inset from the window edge, with Anton headings over a rule.

## Controls and commands

Everything uses OmniWM's stock widgets: click a cell for its panel. The sound panel adds a
microphone card (mute and input level). Choose the style in **Settings > Styles & Widgets**;
the bar background is a static drawing (no ongoing GPU use) with its strength under **Bar**.

Widget authors: the style answers an optional `look.chip(ctx, {label, value, hue, symbol, quiet})`,
so your own widgets can render as title-block cells.

## Credits and licences

Style code is GPL-2.0-only (see [LICENSE](LICENSE)); it builds on OmniWM's Default skin by
OmniNull. Fonts are SIL Open Font License 1.1, notices in `fonts/`: Anton, Inter and
JetBrains Mono.
