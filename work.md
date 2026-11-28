# AngolMag — work log

## SRS fixes (planned)

Two flaws found in `lib/main.dart`:

1. **Stale card on review** — in `reviewPassive` and `reviewActive`, the line that reloads the card from Hive is commented out:
   `// card = f.Card.fromJson(await passiveCardsBox.get(currentWord.value));`
   The global `card` variable may be stale or from a different word, so `fsrs.repeat` can schedule on the wrong data.
   **Fix:** uncomment / rewrite as `card = f.Card.fromJson(await <mode>CardsBox.get(currentWord.value));` before calling `fsrs.repeat`.

2. **No review history** — only the current card state, due date and state string are stored. Past ratings are lost, so stability/difficulty trends can't be inspected.
   **Fix:** add two append-only Hive boxes, `passiveHistoryBox` and `activeHistoryBox`. After each review, push an entry:
   `{rating, at (ISO-8601), stability, difficulty, due, state}` keyed by the word. Old entries stay; nothing is overwritten.

## Also pending

- `plusFivePassive` / `plusFiveActive` have no bounds check on `englishWords[i]` — will throw if the word list is shorter than the box length.
- No backup or sync for the Hive boxes; data loss is possible on clear or crash.
- `currentWord` is shared globally between passive and active modes, which can confuse which card is being reviewed.

## Payment model target

- **First 500 words free.** The freemium gate should open after 500 words of vocabulary have been reviewed (across passive and/or active). Everything beyond that requires a paid plan.

## Related (yibu repo, not this one)

- Speech recognition: add a `bothLangs()` helper so `recognition.lang` accepts both the UI language and the practice language (e.g. `hu-HU,en-US`) instead of only the practice language. Frontend-only change in `index.html`.
- Cloudflare Workers (`yibu-stt-test`, `maria-tutor`): optional `language` parameter for Whisper; tutor system prompt should reply in the learner's language when they speak it, gently encouraging the target language.
