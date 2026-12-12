# Localized Play screenshots

`tool/build.py` renders the eight phone screenshots (1080x1920) and the
feature graphic (1024x500) for every language in `tool/captions.json`, with
headless Chrome. It is a local copy of the layout in the design artifact
("Pourfect Play Store Screenshots"); the app images inside the phone frames
are that artifact's `project/uploads/*.png` (English UI).

- 2026-12-12: first localized sets (pt-BR, es-419, ru-RU, tr-TR, id, de-DE,
  ja-JP, ko-KR, zh-CN, zh-TW; zh-HK uses zh-TW).
- Screenshot 8 no longer says "No timers" (the level clock exists) and the
  settings capture has the account's email covered.
- Fonts per script: Bagel Fat One (Latin), Rubik (Cyrillic, and all of
  Turkish: Bagel lacks ı ş ğ İ), M PLUS Rounded 1c (ja), Jua (ko), Noto Sans
  SC/TC (zh). Japanese breaks at phrases (`word-break: auto-phrase`); Chinese
  titles carry manual `\n` breaks in captions.json.
- Captions must match the app's own words (glossary): Daily Pour, world
  names, SORTED!.
