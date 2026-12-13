## 0.0.1

* Initial release.

## 0.0.3

* Fix pronunciation issues for specific words (hijacked, illuminates, retrieved)
* Add missing inflected forms to US Gold dictionary 
* Enhance silver dictionary coverage for better word family support
* Improve dictionary fallback mechanism verification
* Add comprehensive test coverage for dictionary hierarchy

## 0.0.2

* Add number-to-words conversion
## Unreleased

* `Lexicon.initializeWithData`: initialize from dictionaries that are already loaded (for isolates, where assets are not at hand).
* Pronounce inflected forms that are not in the dictionaries like misaki does: `stemS` (-s, -es, -ies, 's), `stemEd` and `stemIng`, with misaki's rules for the ending sound (jumped /t/, lived /d/, wanted /ᵻd/, boxes /ᵻz/, flapped t in US English). Trailing apostrophes (`boys'`) are handled.
* Fix: `TO` is special only for the tags `TO` and `IN`; before, every word tagged `IN` was pronounced as "to".
* Add tests for the stem handlers.
* `Lexicon.addPronunciations`: add pronunciations for words that are in neither dictionary (for example names, from a table made with espeak-ng). The words count as known, so `Dorothy's`, `-ed` and `-ing` forms are built from them; dictionary entries are never replaced.
* A trailing apostrophe (`characters'`, `boys'`) is dropped and the word looked up with its -s/-ed/-ing stems, not only as a dictionary word.
