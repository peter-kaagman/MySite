# Issue 77: ImageAsset architectuur en pipeline

## Doel
Een robuuste, uitbreidbare ImageAsset-module ontwerpen en implementeren die:
- Alle afbeeldingsmetadata (alt, caption, types, sizes, etc.) uit JSON laadt
- Zelfstandig ontbrekende formaten/types kan genereren (bijv. webp, thumbnails)
- Consistentie afdwingt tussen metadata en daadwerkelijke bestanden
- Herbruikbaar is in uploader, gallery, en HTML-rendering

## Huidige stand van zaken
- MySite::ImageAsset is geïntroduceerd als Moo-object
- Attributen: src (required), alt, caption, types, sizes
- Metadata wordt bij initialisatie uit public/images/meta.json geladen
- as_figure_html genereert een semantisch correcte <figure>-structuur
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

---
Laatste update: 2026-03-04
