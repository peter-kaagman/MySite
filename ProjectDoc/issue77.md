# Issue 77: ImageAsset architectuur en pipeline

## Doel
Een robuuste, uitbreidbare ImageAsset-module ontwerpen en implementeren die:
- Alle afbeeldingsmetadata (alt, caption, types, sizes, etc.) uit JSON laadt
- Zelfstandig ontbrekende formaten/types kan genereren (bijv. webp, thumbnails)
- Consistentie afdwingt tussen metadata en daadwerkelijke bestanden
- Herbruikbaar is in uploader, gallery, en HTML-rendering

## Huidige stand van zaken
## Statusupdate 2026-03-05 (einde werkdag)

- De class method `_rebuild_meta_file` is aangepast: rebuild van meta.json gebeurt nu door álle individuele JSON-bestanden in `public/images/` te scannen en samen te voegen, met `base` als key.
- Hierdoor worden alle varianten en metadata correct meegenomen, zonder dat varianten elkaar overschrijven.
- De normalisatie van bestandsnamen en het ophalen van metadata werkt nu robuust, ongeacht met welke variant een ImageAsset wordt geïnitialiseerd.
- De BUILD-methode vult de properties (`base`, `_suffix`, `_ext`) en haalt metadata uit meta.json, met fallback naar rebuild als meta.json ontbreekt.
- De code is opgeschoond en getest; de pipeline is nu betrouwbaar en klaar voor verdere integratie.

Reflectie: De gekozen aanpak (scannen van individuele JSON-bestanden als bron) blijkt eenvoudiger, robuuster en toekomstbestendig. De image pipeline is nu goed onderhoudbaar en uitbreidbaar. Tijd om het een dag te noemen!

- Parser (MdParser) gebruikt ImageAsset om <figure> blokken te vervangen

## Wensen en plannen
- Validatie: check of alle in JSON genoemde types/sizes fysiek bestaan
- Automatisch genereren van ontbrekende varianten bij initialisatie (of on-demand)
- ImageAsset als centrale plek voor alle image-logica (ook in uploader en gallery)
- JSON is de bron van waarheid; alle properties expliciet in JSON
- Eenvoudige uitbreidbaarheid voor toekomstige velden (bijv. copyright, photographer)
- Pad naar meta.json en images configureerbaar maken
- (Optioneel) Caching van metadata voor performance

## Naam-normalisatie bij ImageAsset-initialisatie

- ImageAsset moet kunnen worden geïnitialiseerd met élke variant van een bestandsnaam (origineel, thumbnail, webp, medium, etc.).
- De module moet zelf de 'basisnaam' (canonical/originele naam) kunnen afleiden door bekende suffixen (_medium, _big, _thumb, .webp, etc.) en extensies te strippen.
- Op basis van deze basisnaam zoekt ImageAsset de juiste entry in de JSON en beheert alle varianten.
- Dit maakt het mogelijk om ImageAsset direct te gebruiken bij upload, ongeacht welke variant als eerste beschikbaar is.
- Aanpak: helper toevoegen (bijv. _canonical_src of normalize_src) die uit elke variant de basisnaam haalt en deze als key gebruikt voor metadata lookup en variantgeneratie.
- Documentatie en conventies voor naamgeving zijn essentieel voor consistentie in de hele pipeline.

## Reflectie: OO-aanpak en uitbreidbaarheid

- Tijdens het ontwerpen van ImageAsset blijkt dat een OO-aanpak (objecten voor images, articles, pages, etc.) veel voordelen biedt qua structuur, onderhoudbaarheid en uitbreidbaarheid.
- Dit opent echter ook de deur naar steeds meer ideeën en mogelijke refactors ("can of worms").
- Een mogelijke vervolgstap ("could have") is het introduceren van Article- en Page-objecten, zodat content en logica verder geüniformeerd en herbruikbaar worden.
- Belangrijk: focus behouden en iteratief werken. Niet alles hoeft in één keer; documenteer ideeën en pak ze op wanneer het past in de roadmap.

## Voordelen van deze aanpak
- DRY: alle logica op één plek
- Minder code in uploader, gallery, parser
- Consistente en complete metadata
- Makkelijk uit te breiden en te testen

## Actiepunten
- [ ] meta attribuut verwijderen als die niet nodig is
- [ ] check_and_generate_variants methode toevoegen aan ImageAsset
- [ ] ImageAsset integreren in uploader
- [ ] Pad naar meta.json configureerbaar maken
- [ ] (Optioneel) metadata caching implementeren

## ToDO: Migratie van ImageUpload naar ImageAsset

Doel: ImageAsset wordt de centrale plek voor image-logica (normalisatie, varianten, metadata, validatie van consistency), terwijl ImageUpload alleen upload-flow en request/response afhandelt.

- [ ] Inventariseer en label alle processing-methodes in `MySite::ImageUpload` (resize, webp, metadata, json-write) als "migreren" of "upload-flow".
- [ ] Voeg in `MySite::ImageAsset` een publieke methode toe voor variantverwerking (bijv. `check_and_generate_variants`).
- [ ] Verplaats resize-logica (`_generate_resized_versions`, `_resize_and_save`) naar `MySite::ImageAsset`.
- [ ] Verplaats WebP-logica (`_generate_webp_version`, `_generate_webp_for`) naar `MySite::ImageAsset`.
- [ ] Bepaal definitief of EXIF/copyright-logica in ImageAsset hoort; zo ja, verplaatsen, anders expliciet documenteren waarom niet.
- [ ] Verplaats metadata-opbouw/schrijflogica (JSON per image + `meta.json` consistency) naar `MySite::ImageAsset`.
- [ ] Laat `MySite::ImageUpload::_process_image` alleen nog delegeren naar `MySite::ImageAsset`.
- [ ] Voeg validatie toe: alle varianten in JSON moeten fysiek bestaan; ontbrekende varianten automatisch genereren of markeren.
- [ ] Voeg tests toe per stap (unit voor ImageAsset, integratie voor upload + parser).
- [ ] Ruim dubbele of dode code in `MySite::ImageUpload` op na migratie.

Acceptatiecriteria:
- Uploader bevat geen directe resize/webp-implementatie meer (alleen flow/delegatie).
- ImageAsset beheert varianten en metadata consistent vanuit 1 plek.
- Bestaande upload- en parserfunctionaliteit blijft werken zonder regressies.

## Samenvatting ontwerpbeslissingen en discussie (maart 2026)

- ImageAsset krijgt drie private properties bij initialisatie: de genormaliseerde basisnaam (zonder suffix/extensie), het formaat/suffix (zoals thumb, medium, of 'original'), en de extensie (zoals jpg, webp).
- De normalisatie gebeurt via een helper die alle drie de delen teruggeeft; BUILD vult de properties in.
- Bij ontbreken van een suffix wordt standaard 'original' gebruikt, zodat logica altijd op de suffix-property kan vertrouwen.
- Bij initialisatie wordt metadata uit meta.json opgehaald. Als meta.json niet bestaat, of de image ontbreekt, wordt het bestand (of de entry) automatisch aangemaakt of aangevuld.
- Als een image na rebuild nog steeds niet in meta.json staat, wordt een fallback-image ('sorry not here') gebruikt.
- Periodieke rebuild van meta.json is eenvoudig: bestand verwijderen, waarna het automatisch opnieuw wordt opgebouwd bij de eerste image-aanvraag.
- Incrementele updates: ontbrekende images worden alleen toegevoegd als ze fysiek bestaan; geen onnodige rebuilds.
- Deze aanpak zorgt voor een robuuste, onderhoudsarme en consistente image pipeline, met duidelijke scheiding van verantwoordelijkheden en flexibiliteit voor toekomstige uitbreidingen.

## Statusupdate 2026-03-10 (gesprek + refactorstap)

### Bevindingen uit het gesprek

- `ImageAsset` is op dit moment nog deels skeleton/manager: metadata en normalisatie zitten er al in, maar een groot deel van resize/webp/JSON-processing staat nog in `ImageUpload`.
- Architectuurkeuze bevestigd: `_upload_image` moet een thin handler zijn.
- Auth/sessie-checks horen in de route handler, niet in `ImageAsset`.
- `ImageAsset` krijgt afhankelijkheden bij voorkeur geïnjecteerd (zoals `conf`), met eventueel fallback; dit maakt testen en hergebruik eenvoudiger.
- De check `request->upload('image')` doet alleen request-level aanwezigheid van upload checken; persistente opslag naar filesysteem gebeurt pas later bij `copy_to`.
- `BUILD` in `ImageAsset` voelt nu te zwaar door metadata-IO/rebuild side effects; wens is om `BUILD` lichter te maken en metadata-acties expliciet via methodes te laten lopen.

### Vandaag gerealiseerd

- `ImageAsset` uitgebreid met upload-contract:
	- `prepare_upload()` toegevoegd.
	- `ok` en `response` toegevoegd als eenduidig Go/NoGo-resultaat.
	- `upload` en `conf` als context-attributen toegevoegd.
- `_upload_image` aangepast naar orchestration-flow:
	- auth + upload-aanwezigheid
	- `ImageAsset->new(upload => ..., conf => ...)`
	- `prepare_upload()`
	- early return via `MySite::ErrorHandler::json_error(%{ $asset->response })` bij NoGo
	- bestaande save/process-routines blijven voorlopig actief.

### Huidige status

- Hybrid fase actief: de eerste validatie-gating loopt nu via `ImageAsset`, terwijl save + image processing nog in `ImageUpload` zitten.
- Nog te migreren naar `ImageAsset`:
	- `_validate_and_save_upload`
	- `_process_image`
	- resize/webp/helpers en metadata-schrijflogica
- Conclusie: richting en contract staan nu goed; volgende stap is gecontroleerde verplaatsing van processing-methodes zonder regressies.

---
Laatste update: 2026-03-10
